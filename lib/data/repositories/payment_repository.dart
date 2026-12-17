import '../models/payment_method_model.dart';
import '../models/payment_result_model.dart';
import '../models/payment_status_model.dart';
import '../services/payment_service.dart';

/// Repositorio del flujo de pago (requiere conexión).
class PaymentRepository {
  PaymentRepository._();

  static final PaymentRepository instance = PaymentRepository._();

  final PaymentService _service = PaymentService.instance;

  /// `POST /payment-front` con el payload del sitio oficial.
  ///
  /// - CUP → [paymentMethod] = `come2pay` (navegador externo).
  /// - EUR/USD → métodos Bidaiondo (WebView).
  Future<PaymentResultModel> initPayment({
    required List<String> reservationIds,
    required String currency,
    required String paymentMethod,
    PaymentContact contact = const PaymentContact(),
  }) =>
      _service.initPayment(
        reservationIds: reservationIds,
        currency: currency,
        paymentMethod: paymentMethod,
        contact: contact,
      );

  /// Métodos de tarjeta aceptados por Bidaiondo para ese importe/moneda.
  Future<List<PaymentMethodModel>> listBidaiondoCards({
    required double amount,
    required String moneda,
  }) =>
      _service.listBidaiondoCards(amount: amount, moneda: moneda);

  Future<PaymentStatusModel> checkStandby(String paymentId) =>
      _service.checkStandby(paymentId);
}
