import 'dart:convert';
import 'dart:math';

import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';

/// Resultado de un pago iniciado con Transfermóvil.
///
/// [reference] es el `id_transaccion` enviado a Transfermóvil (en el QR y,
/// si se abre la app, en el intent) y, a la vez, la referencia local que
/// debe conservar el usuario como comprobante.
class PendingPaymentResult {
  /// `id_transaccion` del pago (único por intento, formato `PCAR-p-...`).
  final String reference;

  /// Reserva de PEDROCARR a la que corresponde el pago.
  final String reservationId;

  /// Importe en CUP pre-cargado en Transfermóvil.
  final double amountCup;

  /// Momento en que se generó el intento de pago.
  final DateTime createdAt;

  const PendingPaymentResult({
    required this.reference,
    required this.reservationId,
    required this.amountCup,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'reference': reference,
        'reservation_id': reservationId,
        'amount_cup': amountCup,
        'created_at': createdAt.toIso8601String(),
      };

  static PendingPaymentResult fromJson(Map<String, dynamic> j) =>
      PendingPaymentResult(
        reference: j['reference']?.toString() ?? '',
        reservationId: j['reservation_id']?.toString() ?? '',
        amountCup:
            j['amount_cup'] is num ? (j['amount_cup'] as num).toDouble() : 0,
        createdAt:
            DateTime.tryParse(j['created_at']?.toString() ?? '') ??
                DateTime.now(),
      );
}

/// Pago nativo con Transfermóvil para PEDROCARR (solo Android).
///
/// Parámetros del comercio PEDROCARR (confirmados con el **QR real** de
/// pedrocarr.com, decodificado del sitio oficial):
///
/// ```json
/// {
///     id_transaccion: PCAR-p-00000-31975,
///     importe: 18000,
///     moneda: "CUP",
///     numero_proveedor: 4113072,
///     version: ""
/// }
/// ```
///
///   - `numero_proveedor` → **4113072** (cuenta comercial de PEDROCARR).
///   - `moneda`            → **CUP**.
///   - `version`           → **""** (vacía; sin comillas en el QR real).
///   - `titulo`            → **NO se envía** (PEDROCARR no lo usa).
///
/// ── ¿`id_transaccion` fijo o aleatorio? (RESUELTO con el QR) ────────
///
/// El QR oficial usa el formato **`PCAR-p-00000-NNNNN`**. Al generar varios
/// pagos, la parte media (`-p-00000-`) se mantiene y **el tramo final varía**
/// (`31975`, `52081`, …): es un número aleatorio/único POR PAGO.
///
/// Ese identificador **NO sale de la API de PEDROCARR**: la API
/// (api.pedrocarr.com/v1) no expone ningún endpoint de Transfermóvil ni
/// devuelve ids para este flujo (los pagos web en CUP van por come2pay).
/// Es el propio front-end de pedrocarr.com quien lo construye en el
/// cliente, igual que el `id_transaccion=ESTATICO` de los QR fijos de otros
/// comercios. La app móvil replica EXACTAMENTE ese formato:
///
///   - `PCAR`      → prefijo del comercio (PEDROCARR).
///   - `-p-`       → separador fijo observado en el QR real.
///   - `00000`     → tramo medio, constante en el QR real.
///   - `NNNNN`     → 5 dígitos aleatorios por intento (lo que varía).
///
/// Así, el pago queda identificado sin ambigüedad: el id viaja en la
/// operación (QR o intent), aparece en el SMS/notificación del comercio y
/// se registra localmente como comprobante. El pago se acredita en la
/// cuenta comercial 4113072; la reserva se confirma cuando PEDROCARR
/// verifique el pago (este flujo no tiene `check-standby`).
class TransfermovilService {
  TransfermovilService._();

  /// Paquete oficial de la app Transfermóvil (ETECSA).
  static const String _packageName = 'cu.etecsa.cubacel.tr.tm';

  /// Número de proveedor comercial de PEDROCARR (QR oficial).
  static const String _providerNumber = '4113072';

  /// Transfermóvil solo opera en CUP.
  static const String _currency = 'CUP';

  /// PEDROCARR envía la versión vacía (a diferencia de OCPI, que usa "5").
  static const String _protocolVersion = '';

  /// Prefijo del `id_transaccion` observado en el QR real de PEDROCARR.
  static const String _idPrefix = 'PCAR';

  /// Tramo medio fijo observado en el QR real (`PCAR-p-00000-31975`).
  static const String _idMiddle = '00000';

  /// Máximo de intents pendientes conservados localmente.
  static const int _maxStoredPendings = 20;

  /// ¿La plataforma actual puede abrir Transfermóvil?
  /// (Android nativo; en web/iOS el pago nativo no está disponible,
  /// pero el QR se puede mostrar en cualquier plataforma).
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // ── 1. Preparar el pago (QR + referencia) ───────────────────────────

  /// Prepara un pago de Transfermóvil SIN abrir la app: genera el
  /// `id_transaccion` único (formato `PCAR-p-00000-NNNNN`), lo registra
  /// localmente como comprobante y devuelve el resultado.
  ///
  /// El QR se construye con [buildQrPayloadText] usando la MISMA referencia,
  /// de modo que escanear el QR o abrir la app (con
  /// [openTransfermovilApp]) produzcan la misma operación.
  static Future<PendingPaymentResult> preparePayment({
    required double amountInCup,
    required String reservationId,
  }) async {
    if (amountInCup <= 0) {
      throw ArgumentError('El importe del pago debe ser mayor que cero.');
    }

    final String reference = _generatePaymentReference();
    final DateTime createdAt = DateTime.now();

    debugPrint('[Transfermóvil] Pago preparado: '
        'reserva=$reservationId, id_transaccion=$reference, '
        '$amountInCup CUP, proveedor=$_providerNumber');

    // Comprobante local: best-effort, nunca bloquea el pago.
    try {
      await _registerPending(
        reference: reference,
        reservationId: reservationId,
        amountCup: amountInCup,
        createdAt: createdAt,
      );
    } catch (e) {
      debugPrint('[Transfermóvil] No se pudo registrar el pendiente: $e');
    }

    return PendingPaymentResult(
      reference: reference,
      reservationId: reservationId,
      amountCup: amountInCup,
      createdAt: createdAt,
    );
  }

  // ── 2. Abrir la app de Transfermóvil (opcional) ────────────────────

  /// Abre Transfermóvil en "Pago en línea" con el importe y la referencia
  /// indicados (mecanismo validado: `ACTION_SEND` de `text/plain` con el
  /// JSON del comercio; la app carga los datos automáticamente).
  ///
  /// Debe usarse con la referencia devuelta por [preparePayment] para que
  /// el intent y el QR compartan el mismo `id_transaccion`.
  static Future<void> openTransfermovilApp({
    required double amountInCup,
    required String idTransaccion,
  }) async {
    if (!isSupported) {
      throw UnsupportedError(
          'Transfermóvil solo está disponible en Android.');
    }
    final String jsonString = json.encode(
      buildPaymentPayload(
        amountInCup: amountInCup,
        idTransaccion: idTransaccion,
      ),
    );

    debugPrint('[Transfermóvil] Abriendo app con payload: $jsonString');

    final AndroidIntent intent = AndroidIntent(
      package: _packageName,
      action: 'android.intent.action.SEND',
      type: 'text/plain',
      arguments: <String, dynamic>{
        'android.intent.extra.TEXT': jsonString,
      },
      flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
    );

    try {
      await intent.launch();
    } catch (e) {
      throw Exception('No se pudo abrir Transfermóvil: $e');
    }
  }

  /// Prepara el pago y abre Transfermóvil de una vez (atajo equivalente a
  /// llamar [preparePayment] seguido de [openTransfermovilApp]).
  static Future<PendingPaymentResult> makeOnlinePayment({
    required double amountInCup,
    required String reservationId,
  }) async {
    final pending = await preparePayment(
      amountInCup: amountInCup,
      reservationId: reservationId,
    );
    await openTransfermovilApp(
      amountInCup: amountInCup,
      idTransaccion: pending.reference,
    );
    return pending;
  }

  // ── 3. Payloads: QR (texto exacto) e intent (JSON) ──────────────────

  /// Deeplink OFICIAL de Transfermóvil que construye la web de
  /// PEDROCARR a partir del `qrJson` que devuelve `POST /payment`
  /// (gateway `transfermovil`):
  /// `transfermovil://tm_compra_en_linea/action?id_transaccion=...`
  /// `&importe=...&moneda=...&numero_proveedor=...`
  ///
  /// La app de ETECSA lo resuelve directamente (no requiere el intent
  /// SEND); se lanza con `launchUrl` (externalApplication).
  static String buildDeepLinkFromQrJson(Map<String, dynamic> qrJson) {
    final id = qrJson['id_transaccion']?.toString() ?? '';
    if (id.isEmpty) return '';
    final amount = qrJson['importe']?.toString() ?? '';
    final currency = qrJson['moneda']?.toString() ?? _currency;
    final provider =
        qrJson['numero_proveedor']?.toString() ?? _providerNumber;
    return 'transfermovil://tm_compra_en_linea/action'
        '?id_transaccion=$id'
        '&importe=$amount'
        '&moneda=$currency'
        '&numero_proveedor=$provider';
  }

  /// Abre el deeplink de Transfermóvil con `url_launcher`
  /// (mecanismo oficial de la web). Devuelve false si no se pudo abrir.
  static Future<bool> launchDeepLink(String deepLink) async {
    if (deepLink.isEmpty) return false;
    try {
      final uri = Uri.parse(deepLink);
      if (!await canLaunchUrl(uri)) return false;
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Texto EXACTO que lleva el QR oficial de PEDROCARR (decodificado del
  /// sitio con el lector de Transfermóvil): JSON relajado con sangría de
  /// 4 espacios, valores numéricos sin comillas y `moneda`/`version`
  /// entrecomillados.
  ///
  /// Ejemplo (identico al QR real):
  /// ```json
  /// {
  ///     id_transaccion: PCAR-p-00000-31975,
  ///     importe: 18000,
  ///     moneda: "CUP",
  ///     numero_proveedor: 4113072,
  ///     version: ""
  /// }
  /// ```
  static String buildQrPayloadText({
    required double amountInCup,
    required String idTransaccion,
  }) {
    final bool isWhole =
        amountInCup.truncateToDouble() == amountInCup;
    final String importe =
        isWhole ? amountInCup.toInt().toString() : amountInCup.toStringAsFixed(2);

    return '{\n'
        '    id_transaccion: $idTransaccion,\n'
        '    importe: $importe,\n'
        '    moneda: "$_currency",\n'
        '    numero_proveedor: $_providerNumber,\n'
        '    version: "$_protocolVersion"\n'
        '}';
  }

  /// Mapa JSON que se envía a la app de Transfermóvil por intent
  /// (mecanismo validado por el comercio: `json.encode` de este mapa).
  ///
  /// ```json
  /// {
  ///   "id_transaccion": "PCAR-p-00000-31975",
  ///   "importe": 18000.0,
  ///   "moneda": "CUP",
  ///   "numero_proveedor": "4113072",
  ///   "version": ""
  /// }
  /// ```
  static Map<String, dynamic> buildPaymentPayload({
    required double amountInCup,
    String? idTransaccion,
  }) {
    return <String, dynamic>{
      'id_transaccion': idTransaccion ?? _generatePaymentReference(),
      'importe': amountInCup,
      'moneda': _currency,
      'numero_proveedor': _providerNumber,
      'version': _protocolVersion,
    };
  }

  /// Genera un `id_transaccion` único por intento de pago, con el formato
  /// observado en el QR real de PEDROCARR: `PCAR-p-00000-NNNNN`
  /// (los últimos 5 dígitos son los que varían entre pagos).
  static String _generatePaymentReference() {
    final String rnd =
        Random.secure().nextInt(100000).toString().padLeft(5, '0');
    return '$_idPrefix-p-$_idMiddle-$rnd';
  }

  /// Valida el formato de una referencia generada por este servicio
  /// (mismo patrón que el QR real: `PCAR-p-00000-31975`).
  static bool isValidPaymentReference(String ref) =>
      RegExp('^$_idPrefix-p-$_idMiddle-\\d{5}\$').hasMatch(ref);

  // ── Registro local de pagos pendientes (comprobantes) ──────────────

  /// Registra el comprobante de un pago cuyo `id_transaccion` lo generó
  /// el SERVIDOR (flujo `POST /payment` → `data.data.qrJson`), igual que
  /// haría [preparePayment] con una referencia local.
  static Future<void> registerServerReference({
    required String reference,
    required String reservationId,
    required double amountCup,
  }) async {
    await _registerPending(
      reference: reference,
      reservationId: reservationId,
      amountCup: amountCup,
      createdAt: DateTime.now(),
    );
  }

  static Future<void> _registerPending({
    required String reference,
    required String reservationId,
    required double amountCup,
    required DateTime createdAt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = <Map<String, dynamic>>[
      PendingPaymentResult(
        reference: reference,
        reservationId: reservationId,
        amountCup: amountCup,
        createdAt: createdAt,
      ).toJson(),
      ..._decodePendings(prefs.getString(StorageKeys.pendingPayments)),
    ];
    if (stored.length > _maxStoredPendings) {
      stored.removeRange(_maxStoredPendings, stored.length);
    }
    await prefs.setString(
        StorageKeys.pendingPayments, json.encode(stored));
  }

  static List<Map<String, dynamic>> _decodePendings(String? raw) {
    if (raw == null || raw.isEmpty) return const <Map<String, dynamic>>[];
    try {
      final decoded = json.decode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList(growable: false);
      }
    } catch (_) {/* caché corrupta: se ignora */}
    return const <Map<String, dynamic>>[];
  }

  /// Pagos pendientes registrados localmente (más reciente primero).
  static Future<List<PendingPaymentResult>> pendingPayments() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _decodePendings(prefs.getString(StorageKeys.pendingPayments))
          .map(PendingPaymentResult.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const <PendingPaymentResult>[];
    }
  }

  @visibleForTesting
  static String debugGeneratePaymentReference() => _generatePaymentReference();
}
