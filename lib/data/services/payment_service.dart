import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/dio_client.dart';
import '../models/payment_method_model.dart';
import '../models/payment_result_model.dart';
import '../models/payment_status_model.dart';

/// Datos de contacto del pagador que exige `POST /payment`
/// (mismos campos del formulario de pago del sitio oficial).
class PaymentContact {
  final String name;
  final String lastName;
  final String email;
  final String documentValue;
  final String phoneNumber;

  /// Id del prefijo telefónico (53 = Cuba en el sitio oficial).
  final int phoneCallingCodeId;

  const PaymentContact({
    this.name = '',
    this.lastName = '',
    this.email = '',
    this.documentValue = '',
    this.phoneNumber = '',
    this.phoneCallingCodeId = 53,
  });

  bool get isEmpty => name.isEmpty && lastName.isEmpty && email.isEmpty;
}

/// Pago multi-moneda de PEDROCARR (contrato extraído del bundle oficial de
/// www.pedrocarr.com y verificado en vivo contra api.pedrocarr.com):
///
///  - Endpoint: **`POST /payment`** (`payReservations` de la web; la web
///    NO usa `/payment-front`).
///  - Payload oficial (`onPay()` del componente de pago):
///    ```json
///    {
///      "name": "...", "lastName": "...", "email": "...",
///      "documentValue": "...", "phoneNumber": "...",
///      "PhoneCallingCodeId": {"id": 53},
///      "gateway": "come2pay" | "bidaiondo" | "transfermovil" | "enzona",
///      "paymentMethod": "come2pay" | "visa" | "transfermovil" | ...,
///      "ReservationIds": [123, ...],
///      "description": "Pago de reserva mediante pasarela",
///      "currency": "CUP" | "EUR" | "USD",
///      "amex": 2,               // solo Bidaiondo (mapa BIDAIONDO_AMEX)
///      "gatewayType": "81",     // solo Bidaiondo, como string
///      "returnUrl": "<web>/my-reservations"  // solo come2pay, EN EL BODY
///    }
///    ```
///  - Respuestas:
///    - Bidaiondo: `data.form` (HTML con inputs ocultos) → WebView.
///    - come2pay: `data.url` → navegador externo.
///    - Transfermóvil/EnZona: `data.PaymentId` + `data.data.{success, qr
///      (base64), qrJson {id_transaccion, importe, moneda,
///      numero_proveedor}}` → QR del servidor + deeplink oficial
///      `transfermovil://tm_compra_en_linea/action?...`.
///  - Estado: `GET /payment/check-standby/{id}` (la web lo usa con el id
///    del grupo y lee `hasStandBy`).
class PaymentService {
  PaymentService._();

  static final PaymentService instance = PaymentService._();

  Dio get _dio => DioClient.dio;

  /// Inicializa el pago de una reserva con el payload exacto del sitio
  /// oficial (`POST /payment`).
  ///
  /// - [reservationIds]: los ids de reserva del grupo (respuesta de
  ///   `POST /reservation-group` → `data.ReservationIds`).
  /// - [paymentMethod] determina el `gateway` (mapa oficial `getGateway`).
  /// - come2pay recibe `returnUrl` EN EL BODY (no en un header).
  /// - Los métodos Bidaiondo añaden `amex` (índice oficial) y
  ///   `gatewayType` como string.
  Future<PaymentResultModel> initPayment({
    required List<String> reservationIds,
    required String currency,
    required String paymentMethod,
    PaymentContact contact = const PaymentContact(),
  }) async {
    final gateway = PaymentMethodModel.gatewayFor(paymentMethod);
    final isBidaiondo = gateway == ApiConfig.gatewayBidaiondo;
    final isCome2Pay = gateway == ApiConfig.gatewayCome2pay;

    // La web envía los ids tal cual llegan del grupo (números);
    // se normalizan a int cuando es posible.
    final ids = reservationIds
        .map((id) => int.tryParse(id) ?? id)
        .toList(growable: false);

    final response = await _dio.post(
      ApiConfig.paymentFront,
      data: <String, dynamic>{
        if (!contact.isEmpty) ...<String, dynamic>{
          'name': contact.name,
          'lastName': contact.lastName,
          'email': contact.email,
          'documentValue': contact.documentValue,
          'phoneNumber': contact.phoneNumber,
          'PhoneCallingCodeId': {'id': contact.phoneCallingCodeId},
        },
        'gateway': gateway,
        'paymentMethod': paymentMethod,
        'ReservationIds': ids,
        'description': ApiConfig.paymentDescription,
        'currency': currency,
        if (isBidaiondo) ...<String, dynamic>{
          'amex': PaymentMethodModel.amexIndex(paymentMethod),
          'gatewayType': '${ApiConfig.paymentGatewayType}',
        },
        if (isCome2Pay) 'returnUrl': ApiConfig.paymentReturnUrl,
      },
    );

    final data = response.data;
    if (data is Map) {
      final payment = PaymentResultModel.fromJson(
        Map<String, dynamic>.from(data),
        paymentMethod: paymentMethod,
      );
      final valid = payment.hasServerQr ||
          payment.needsWebView ||
          payment.hasUrl ||
          payment.paymentId.isNotEmpty;
      if (valid) return payment;
    }
    throw _paymentError(data, paymentMethod);
  }

  /// Métodos de pago aceptados por Bidaiondo para un importe y moneda
  /// (`POST /bidaiondo-url-cards` con `{amount, moneda}`).
  ///
  /// Requiere sesión iniciada; en la web se pide justo antes de renderizar
  /// la lista de tarjetas del paso de pago.
  Future<List<PaymentMethodModel>> listBidaiondoCards({
    required double amount,
    required String moneda,
  }) async {
    try {
      final response = await _dio.post(
        ApiConfig.bidaiondoUrlCards,
        data: <String, dynamic>{'amount': amount, 'moneda': moneda},
      );
      final data = response.data;
      List<dynamic> raw = const [];
      if (data is List) {
        raw = data;
      } else if (data is Map) {
        final inner = data['data'] ?? data['cards'] ?? data['result'];
        if (inner is List) raw = inner;
      }
      return PaymentMethodModel.accepted(
        raw.map((e) => e.toString()).toList(growable: false),
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      // Sin lista del backend la UI puede seguir mostrando el catálogo
      // básico; no rompimos el flujo de pago por un fallo de catálogo.
      return const <PaymentMethodModel>[];
    }
  }

  /// Consulta el estado del pago en espera (ambas pasarelas).
  ///
  /// `GET /payment/check-standby/{id}` — el [paymentId] es el
  /// `data.PaymentId` devuelto por `POST /payment`.
  Future<PaymentStatusModel> checkStandby(String paymentId) async {
    final response = await _dio.get(ApiConfig.checkStandby(paymentId));
    final data = response.data;
    if (data is Map) {
      return PaymentStatusModel.fromJson(Map<String, dynamic>.from(data));
    }
    return PaymentStatusModel(
      id: paymentId,
      statusRaw: 'standby',
      paidFlag: false,
    );
  }

  ApiException _paymentError(dynamic data, String paymentMethod) {
    if (data is Map) {
      final errors = data['errors'];
      if (errors is List && errors.isNotEmpty) {
        final first = errors.first;
        if (first is Map) {
          final title = first['title']?.toString() ?? '';
          if (title.isNotEmpty) return ApiException.simple(title);
        }
      }
      final msg = data['message']?.toString() ?? data['error']?.toString();
      if (msg != null && msg.isNotEmpty) return ApiException.simple(msg);
    }
    final gatewayLabel = PaymentMethodModel.gatewayFor(paymentMethod);
    final gateway = gatewayLabel.isEmpty
        ? 'la pasarela'
        : (gatewayLabel == 'bidaiondo'
            ? 'la pasarela Bidaiondo'
            : gatewayLabel);
    return ApiException.simple(
        'No se pudo iniciar el pago con $gateway.');
  }
}
