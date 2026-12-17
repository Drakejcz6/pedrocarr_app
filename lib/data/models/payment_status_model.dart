import '../../core/utils/json_utils.dart';

/// Estado del pago consultado en `GET /payment/check-standby/{id}`.
///
/// La web oficial consume este endpoint con el id del grupo de reserva y
/// lee directamente `response.hasStandBy` (`getReservationTravelIsStandBy`):
/// mientras haya un pago en espera `hasStandBy` es `true`; cuando el pago
/// se concreta pasa a `false`. Además se toleran los formatos con
/// `data.{...}` y los estados textuales habituales
/// (`status`/`paid`/`success`).
class PaymentStatusModel {
  final String id;
  final String statusRaw;
  final bool paidFlag;

  /// `hasStandBy` del backend: `true` = sigue en espera; `false` = ya no
  /// hay pagos pendientes (pagado/anulado). Nulo si la respuesta no lo trae.
  final bool? hasStandBy;

  const PaymentStatusModel({
    required this.id,
    required this.statusRaw,
    required this.paidFlag,
    this.hasStandBy,
  });

  bool get isConfirmed {
    final s = statusRaw.toLowerCase();
    if (paidFlag) return true;
    if (hasStandBy == false) return true;
    return s.contains('confirm') ||
        s.contains('success') ||
        s.contains('paid') ||
        s.contains('approved') ||
        s.contains('complet');
  }

  bool get isRejected {
    final s = statusRaw.toLowerCase();
    return s.contains('reject') || s.contains('denied') || s.contains('fail');
  }

  bool get isCancelled => statusRaw.toLowerCase().contains('cancel');

  /// Seguimos esperando el resultado del pago.
  bool get isStandby {
    if (hasStandBy == true) return true;
    return !isConfirmed && !isRejected && !isCancelled;
  }

  factory PaymentStatusModel.fromJson(Map<String, dynamic> j) {
    final data = JsonUtils.map(j, ['data', 'payment', 'result']);
    final merged = <String, dynamic>{...j, ...data};

    final hasStandByRaw = merged['hasStandBy'] ?? merged['has_standby'];
    final bool? hasStandBy = hasStandByRaw is bool
        ? hasStandByRaw
        : (hasStandByRaw == null
            ? null
            : (hasStandByRaw.toString() == 'true'));

    return PaymentStatusModel(
      id: JsonUtils.str(merged, ['id', 'payment_id', 'paymentId', 'transaction_id']),
      statusRaw: JsonUtils.str(merged, ['status', 'state', 'estado'], 'standby'),
      paidFlag: JsonUtils.boolean(merged, ['paid', 'is_paid', 'success']),
      hasStandBy: hasStandBy,
    );
  }
}
