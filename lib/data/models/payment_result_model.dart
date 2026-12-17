import '../../core/utils/json_utils.dart';

/// Resultado de iniciar un pago con `POST /payment`:
///
///  - **come2pay** (CUP): `url` de checkout para el navegador externo.
///  - **Bidaiondo** (EUR/USD): `data.form` (HTML con los inputs ocultos que
///    hay que enviar por POST) y `data.url` (acción del formulario).
///  - **Transfermóvil / EnZona** (CUP, flujo oficial de la web):
///    `data.PaymentId` + `data.data.success` + `data.data.qr`
///    (PNG en base64) + `data.data.qrJson`
///    (`{id_transaccion, importe, moneda, numero_proveedor}`).
///
/// La web oficial muestra el QR del SERVIDOR (no genera uno local) y
/// construye el deeplink
/// `transfermovil://tm_compra_en_linea/action?id_transaccion=...&importe=...
/// &moneda=...&numero_proveedor=...` a partir de `qrJson`.
class PaymentResultModel {
  final String id;

  /// Id interno del pago en PEDROCARR (`data.PaymentId`), usado para el
  /// sondeo `GET /payment/check-standby/{id}`.
  final String paymentId;
  final String url;

  /// Formulario HTML (inputs ocultos) que el backend genera para
  /// redirigir a la pasarela. Solo Bidaiondo.
  final String formHtml;

  final String status;

  /// Éxito declarado por el backend al iniciar el pago
  /// (`data.data.success` — Transfermóvil/EnZona).
  final bool success;

  /// PNG del QR en base64, tal como lo devuelve el servidor
  /// (`data.data.qr`; puede venir con o sin prefijo `data:image/png;base64,`).
  final String qrBase64;

  /// Payload del QR generado por el servidor (`data.data.qrJson`):
  /// `{id_transaccion, importe, moneda, numero_proveedor}`.
  final Map<String, dynamic> qrJson;

  /// Método con el que se inició el pago (p. ej. `transfermovil`).
  final String paymentMethod;

  const PaymentResultModel({
    required this.id,
    this.paymentId = '',
    required this.url,
    required this.formHtml,
    required this.status,
    this.success = false,
    this.qrBase64 = '',
    this.qrJson = const <String, dynamic>{},
    this.paymentMethod = '',
  });

  bool get hasUrl => url.startsWith('http');

  /// Bidaiondo necesita inyectar el HTML en un WebView y hacer POST a
  /// [url]; come2pay se abre directamente en el navegador externo.
  bool get needsWebView => formHtml.isNotEmpty && hasUrl;

  /// El servidor devolvió un QR para pagos con billetera cubana
  /// (Transfermóvil/EnZona): se muestra la imagen tal cual.
  bool get hasServerQr => qrBase64.isNotEmpty;

  /// `id_transaccion` del pago según el servidor (comprobante del usuario).
  String get transactionReference {
    if (qrJson.isNotEmpty) {
      final ref = qrJson['id_transaccion']?.toString() ?? '';
      if (ref.isNotEmpty) return ref;
    }
    return '';
  }

  /// Importe pre-cargado en el QR del servidor (CUP).
  double get qrAmount {
    if (qrJson.isEmpty) return 0;
    final raw = qrJson['importe'];
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0;
  }

  /// Deeplink oficial de Transfermóvil construido con `qrJson`
  /// (`transfermovil://tm_compra_en_linea/action?...`); vacío si el
  /// servidor no devolvió el payload.
  String get transfermovilDeepLink {
    if (qrJson.isEmpty) return '';
    final id = qrJson['id_transaccion']?.toString() ?? '';
    if (id.isEmpty) return '';
    final amount = qrJson['importe']?.toString() ?? '';
    final currency = qrJson['moneda']?.toString() ?? 'CUP';
    final provider = qrJson['numero_proveedor']?.toString() ?? '';
    return 'transfermovil://tm_compra_en_linea/action'
        '?id_transaccion=$id'
        '&importe=$amount'
        '&moneda=$currency'
        '&numero_proveedor=$provider';
  }

  factory PaymentResultModel.fromJson(Map<String, dynamic> j,
      {String paymentMethod = ''}) {
    final data = JsonUtils.map(j, ['data', 'payment', 'result']);
    final merged = <String, dynamic>{...j, ...data};
    // Bidaiondo y las billeteras cubanas anidan campos en `data.data`
    // (j.data.data.url / .form / .qr / .qrJson / .success).
    final nested = data.isNotEmpty ? JsonUtils.map(data, ['data']) : const <String, dynamic>{};
    final deep = <String, dynamic>{...merged, ...nested};

    // QR del servidor (Transfermóvil/EnZona): `data.data.qr`.
    var qr = JsonUtils.str(deep, ['qr', 'qrBase64', 'qr_base64']);
    // La web acepta el base64 crudo o un data-URI completo.
    if (qr.isNotEmpty && qr.startsWith('data:image')) {
      final comma = qr.indexOf(',');
      if (comma >= 0) qr = qr.substring(comma + 1);
    }

    final qrJson = JsonUtils.map(deep, ['qrJson', 'qr_json']);

    return PaymentResultModel(
      id: JsonUtils.str(deep, [
        'id',
        'payment_id',
        'paymentId',
        'PaymentId',
        'transaction_id',
        'uuid',
      ]),
      paymentId: JsonUtils.str(data.isNotEmpty ? data : j, [
        'PaymentId',
        'paymentId',
        'payment_id',
      ]),
      url: JsonUtils.str(deep, [
        'url',
        'payment_url',
        'paymentUrl',
        'checkout_url',
        'redirect_url',
        'href',
      ]),
      formHtml: JsonUtils.str(deep, ['form', 'form_html', 'formHtml']),
      status: JsonUtils.str(deep, ['status'], 'standby'),
      success: JsonUtils.boolean(deep, ['success']),
      qrBase64: qr,
      qrJson: qrJson,
      paymentMethod: paymentMethod,
    );
  }
}
