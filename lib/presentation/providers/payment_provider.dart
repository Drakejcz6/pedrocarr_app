import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/notifications/local_notifications_service.dart';
import '../../core/storage/session_manager.dart';
import '../../data/models/payment_method_model.dart';
import '../../data/models/payment_result_model.dart';
import '../../data/models/payment_status_model.dart';
import '../../data/models/reservation_model.dart';
import '../../data/repositories/payment_repository.dart';
import '../../data/services/currency_config_service.dart';
import '../../data/services/payment_service.dart' show PaymentContact;
import '../../data/services/transfermovil_service.dart';

/// Flujo de pago multi-moneda de PEDROCARR:
///
///  1. `POST /payment` (payload oficial: gateway + ReservationIds +
///     description + currency + paymentMethod; `returnUrl` en el body
///     para come2pay, `amex`/`gatewayType` para Bidaiondo).
///  2. **CUP → Transfermóvil/EnZona**: el backend devuelve el QR PNG
///     (base64) + `qrJson` + `PaymentId`; la app muestra el QR DEL
///     SERVIDOR (igual que la web) y en Android un botón abre la app de
///     ETECSA con el deeplink oficial
///     `transfermovil://tm_compra_en_linea/action?...`.
///     **come2pay**: URL de checkout en navegador externo.
///     **EUR/USD → Bidaiondo**: WebView que auto-envía el formulario
///     HTML de la pasarela (visa, mastercard, bizum, paypal, ...).
///  3. Al volver: sondeo `GET /payment/check-standby/{paymentId}` cada 3s
///     (máx. 60 s); el backend responde `hasStandBy` (false = pagado).
///  4. Al confirmarse: notificación local de "Pasaje confirmado" +
///     recordatorio programado 1 día antes del viaje.
class PaymentProvider extends ChangeNotifier {
  PaymentProvider();

  final PaymentRepository _repository = PaymentRepository.instance;
  final LocalNotificationsService _notifications = LocalNotificationsService.instance;

  // ── Estado ─────────────────────────────────────────────────────────
  PaymentResultModel? _payment;
  PaymentResultModel? get payment => _payment;

  /// Pago nativo con Transfermóvil en curso (CUP, Android).
  PendingPaymentResult? _transfermovilPending;
  PendingPaymentResult? get transfermovilPending => _transfermovilPending;

  /// ¿Esta plataforma puede abrir la app de Transfermóvil?
  bool get canUseTransfermovil => TransfermovilService.isSupported;

  PaymentStatusModel? _status;
  PaymentStatusModel? get status => _status;

  String? _reservationId;
  String? get reservationId => _reservationId;

  bool _isInitializing = false;
  bool get isInitializing => _isInitializing;

  bool _isPolling = false;
  bool get isPolling => _isPolling;

  bool _browserOpen = false;
  bool get browserOpen => _browserOpen;

  /// True cuando el WebView de Bidaiondo está pendiente de que el
  /// usuario termine en la pasarela.
  bool _awaitingGateway = false;
  bool get awaitingGateway => _awaitingGateway;

  String _error = '';
  String get error => _error;

  int _pollAttempts = 0;
  int get pollAttempts => _pollAttempts;

  bool _timedOut = false;
  bool get timedOut => _timedOut;

  // ── Métodos de pago Bidaiondo (EUR/USD) ────────────────────────────
  List<PaymentMethodModel> _bidaiondoCards = const <PaymentMethodModel>[];
  List<PaymentMethodModel> get bidaiondoCards => _bidaiondoCards;

  bool _isLoadingMethods = false;
  bool get isLoadingMethods => _isLoadingMethods;

  String _selectedMethod = '';
  String get selectedMethod => _selectedMethod;

  /// Moneda de la reserva en curso.
  String _currency = '';
  String get currency => _currency;

  /// ¿La reserva actual se paga con la pasarela internacional?
  bool get isInternational =>
      CurrencyConfigService.isInternationalCurrency(_currency);

  Timer? _timer;
  bool _checking = false;

  /// Guardia para callbacks async que llegan tras dispose (mismo
  /// patrón que TrackingProvider).
  bool _disposed = false;

  ReservationModel? _reservation;

  // ── Preparación del paso de pago ───────────────────────────────────

  /// Carga los métodos aceptados por Bidaiondo para [amount]/[moneda]
  /// (solo se invoca para reservas en EUR/USD).
  Future<void> loadBidaiondoMethods({
    required double amount,
    required String moneda,
  }) async {
    _currency = moneda;
    _isLoadingMethods = true;
    _selectedMethod = '';
    notifyListeners();
    try {
      _bidaiondoCards =
          await _repository.listBidaiondoCards(amount: amount, moneda: moneda);
    } catch (_) {
      _bidaiondoCards = const <PaymentMethodModel>[];
    } finally {
      _isLoadingMethods = false;
      notifyListeners();
    }
  }

  void selectMethod(String apiValue) {
    _selectedMethod = apiValue;
    notifyListeners();
  }

  // ── Pago con billetera cubana (Transfermóvil/EnZona) vía API ──────
  //
  // Flujo OFICIAL de la web (`onTransfermovilPayment` del bundle):
  // `POST /payment {gateway: "transfermovil", paymentMethod:
  // "transfermovil", ReservationIds, currency: "CUP", ...}` responde con
  // `data.PaymentId` + `data.data.success` + `data.data.qr` (PNG en
  // base64) + `data.data.qrJson {id_transaccion, importe, moneda,
  // numero_proveedor}`.
  //
  // La app muestra el QR DEL SERVIDOR (no genera uno local: el backend
  // crea el id_transaccion y así puede conciliar el pago con la
  // reserva), registra la referencia como comprobante y, en Android, un
  // botón abre Transfermóvil con el deeplink oficial construido a
  // partir de `qrJson`. El estado se sondea con
  // `GET /payment/check-standby/{PaymentId}` (hasStandBy).
  Future<bool> prepareTransfermovilPayment(ReservationModel reservation,
      {String method = 'transfermovil'}) async {
    _reservation = reservation;
    _reservationId = reservation.id;
    _currency = reservation.currency;
    _error = '';
    _status = null;
    _payment = null;
    _transfermovilPending = null;
    _timedOut = false;
    _browserOpen = false;
    _awaitingGateway = false;
    _isInitializing = true;
    notifyListeners();

    if (!_validTransfermovil(reservation)) {
      _isInitializing = false;
      notifyListeners();
      return false;
    }

    try {
      // Flujo oficial de la web (`onTransfermovilPayment`): el backend
      // crea el pago y devuelve su propio QR (PNG base64) + qrJson con
      // el id_transaccion + PaymentId para el sondeo.
      _payment = await _repository.initPayment(
        reservationIds: _reservationIdsFor(reservation),
        currency: reservation.currency,
        paymentMethod: method,
        contact: _contactFor(reservation),
      );

      final payment = _payment!;
      if (!payment.hasServerQr &&
          !payment.hasUrl &&
          payment.paymentId.isEmpty) {
        _error = 'El servidor no devolvió el código de pago. '
            'Inténtalo de nuevo en unos minutos.';
        _isInitializing = false;
        notifyListeners();
        return false;
      }

      // Comprobante local con la referencia DEL SERVIDOR.
      final reference = payment.transactionReference;
      final amount = payment.qrAmount > 0
          ? payment.qrAmount
          : reservation.totalAmount;
      if (reference.isNotEmpty) {
        try {
          await TransfermovilService.registerServerReference(
            reference: reference,
            reservationId: reservation.id,
            amountCup: amount,
          );
        } catch (_) {/* el comprobante nunca bloquea el pago */}
      }

      _transfermovilPending = PendingPaymentResult(
        reference: reference.isNotEmpty ? reference : payment.paymentId,
        reservationId: reservation.id,
        amountCup: amount,
        createdAt: DateTime.now(),
      );

      _isInitializing = false;
      notifyListeners();

      // Sondeo del estado con el PaymentId del servidor.
      _startPolling();
      return true;
    } on ApiException catch (e) {
      _error = e.friendlyMessage;
    } on ConnectionException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = friendlyError(e);
    }

    _isInitializing = false;
    notifyListeners();
    return false;
  }

  /// Abre la app de Transfermóvil con el deeplink oficial construido
  /// desde el `qrJson` del servidor (`transfermovil://...`), con el
  /// intent SEND como fallback. Solo Android.
  Future<bool> openTransfermovilAppForPending() async {
    final pending = _transfermovilPending;
    final payment = _payment;
    if (pending == null || payment == null) return false;

    // 1) Deeplink oficial (el mismo que construye la web).
    final deepLink = payment.transfermovilDeepLink;
    if (deepLink.isNotEmpty &&
        await TransfermovilService.launchDeepLink(deepLink)) {
      return true;
    }

    // 2) Fallback: intent SEND con el JSON del comercio.
    try {
      await TransfermovilService.openTransfermovilApp(
        amountInCup: pending.amountCup,
        idTransaccion: pending.reference,
      );
      return true;
    } on UnsupportedError {
      _error = 'Transfermóvil solo está disponible en Android.';
    } catch (e) {
      _error = friendlyError(e);
    }
    notifyListeners();
    return false;
  }

  /// Atajo del flujo API de Transfermóvil (abre además la app en Android).
  Future<bool> startTransfermovilPayment(ReservationModel reservation) async {
    final ok = await prepareTransfermovilPayment(reservation);
    if (ok && TransfermovilService.isSupported) {
      // Best-effort: si falla, el QR sigue en pantalla.
      await openTransfermovilAppForPending();
    }
    return ok;
  }

  bool _validTransfermovil(ReservationModel reservation) {
    if (reservation.currency.toUpperCase() != 'CUP') {
      _error =
          'Transfermóvil solo admite pagos en CUP; usa la pasarela web para '
          '${reservation.currency}.';
      return false;
    }
    if (reservation.totalAmount <= 0) {
      _error = 'El importe de la reserva no es válido.';
      return false;
    }
    // El QR del servidor se puede mostrar en cualquier plataforma (se
    // escanea con otro teléfono); solo el botón de abrir la app
    // requiere Android.
    return true;
  }

  /// Ids de reserva que exige `POST /payment` (`ReservationIds`): los
  /// que devolvió `POST /reservation-group` y, si no, el id del grupo.
  List<String> _reservationIdsFor(ReservationModel reservation) {
    if (reservation.reservationIds.isNotEmpty) {
      return reservation.reservationIds;
    }
    return <String>[reservation.id];
  }

  // ── Iniciar pago ───────────────────────────────────────────────────
  Future<bool> startPayment(
    ReservationModel reservation, {
    String? paymentMethod,
  }) async {
    _reservation = reservation;
    _reservationId = reservation.id;
    _currency = reservation.currency;
    _error = '';
    _status = null;
    _timedOut = false;
    _browserOpen = false;
    _awaitingGateway = false;
    _isInitializing = true;
    notifyListeners();

    // CUP → billetera/come2pay (según el canal elegido);
    // EUR/USD → método Bidaiondo elegido por el usuario.
    final method = isInternational
        ? (paymentMethod ?? _selectedMethod)
        : (paymentMethod ?? 'come2pay');
    if (method.isEmpty) {
      _error = 'Selecciona un método de pago antes de continuar.';
      _isInitializing = false;
      notifyListeners();
      return false;
    }

    try {
      _payment = await _repository.initPayment(
        reservationIds: _reservationIdsFor(reservation),
        currency: reservation.currency,
        paymentMethod: method,
        contact: _contactFor(reservation),
      );
    } on ApiException catch (e) {
      _error = e.friendlyMessage;
      _isInitializing = false;
      notifyListeners();
      return false;
    } on ConnectionException catch (e) {
      _error = e.message;
      _isInitializing = false;
      notifyListeners();
      return false;
    } catch (e) {
      _error = friendlyError(e);
      _isInitializing = false;
      notifyListeners();
      return false;
    }

    _isInitializing = false;
    notifyListeners();

    final payment = _payment!;

    // Billetera cubana (EnZona y similares): QR del servidor en pantalla.
    if (payment.hasServerQr) {
      _transfermovilPending = PendingPaymentResult(
        reference: payment.transactionReference.isNotEmpty
            ? payment.transactionReference
            : payment.paymentId,
        reservationId: reservation.id,
        amountCup: payment.qrAmount > 0
            ? payment.qrAmount
            : reservation.totalAmount,
        createdAt: DateTime.now(),
      );
      _startPolling();
      notifyListeners();
      return true;
    }

    // Bidaiondo: el formulario HTML se envía desde el WebView.
    if (payment.needsWebView) {
      _awaitingGateway = true;
      notifyListeners();
      return true;
    }

    // come2pay: checkout en el navegador externo.
    final opened = await _openInBrowser(payment.url);
    _browserOpen = opened;
    if (!opened) {
      _error = 'No se pudo abrir la página de pago. Revisa tu navegador.';
      notifyListeners();
      return false;
    }

    _startPolling();
    return true;
  }

  /// Contacto del pagador con los nombres de campo del sitio oficial.
  /// Prioridad: datos del usuario autenticado → titular de la reserva.
  PaymentContact _contactFor(ReservationModel reservation) {
    final user = SessionManager.instance.currentUser;
    final titular = reservation.passengers.isNotEmpty
        ? reservation.passengers.first
        : null;

    return PaymentContact(
      name: (user?.firstName.isNotEmpty ?? false)
          ? user!.firstName
          : (titular?.firstName ?? ''),
      lastName: (user?.lastName.isNotEmpty ?? false)
          ? user!.lastName
          : (titular?.lastName ?? ''),
      email: user?.email ?? '',
      documentValue: (user?.documentNumber.isNotEmpty ?? false)
          ? user!.documentNumber
          : (titular?.documentNumber ?? ''),
      phoneNumber: (user?.phone.isNotEmpty ?? false)
          ? user!.phone
          : (titular?.phone ?? ''),
      phoneCallingCodeId: 53, // Cuba, como el sitio oficial.
    );
  }

  /// El WebView de Bidaiondo terminó (usuario volvió del checkout).
  void onGatewayReturn() {
    _awaitingGateway = false;
    _browserOpen = true;
    notifyListeners();
    _startPolling();
  }

  Future<bool> _openInBrowser(String url) async {
    try {
      final uri = Uri.parse(url);
      if (!await canLaunchUrl(uri)) return false;
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  // ── Sondeo del estado ─────────────────────────────────────────────
  void _startPolling() {
    _stopPolling();
    _pollAttempts = 0;
    _timedOut = false;
    _isPolling = true;
    notifyListeners();

    _timer = Timer.periodic(AppConstants.pollInterval, (_) async {
      if (_checking) return;
      _pollAttempts++;
      if (_pollAttempts > AppConstants.maxPollAttempts) {
        _stopPolling();
        _timedOut = true;
        notifyListeners();
        return;
      }
      await checkNow();
    });
  }

  /// Consulta única del estado (también usada por el botón "Ya pagué").
  Future<void> checkNow() async {
    final payment = _payment;
    if (payment == null || _checking) return;
    _checking = true;
    try {
      // El backend identifica el pago por `data.PaymentId` (fallback al
      // id interno para respuestas sin PaymentId).
      final pollId =
          payment.paymentId.isNotEmpty ? payment.paymentId : payment.id;
      final status = await _repository.checkStandby(pollId);
      if (_disposed) return; // el provider murió durante el await
      _status = status;
      if (status.isConfirmed) {
        _stopPolling();
        await _onConfirmed();
      } else if (status.isRejected || status.isCancelled) {
        _stopPolling();
      }
      notifyListeners();
    } on ConnectionException {
      // Sin conexión: seguimos esperando, no rompemos el sondeo.
    } catch (_) {
      // Error puntual del servidor: el sondeo continúa.
    } finally {
      _checking = false;
    }
  }

  Future<void> _onConfirmed() async {
    final reservation = _reservation;
    if (reservation == null) return;
    final departure = reservation.departureDateTime ?? reservation.departure;
    final code = reservation.code.isEmpty ? reservation.id : reservation.code;
    await _notifications.notifyTicketConfirmed(
      reservationId: reservation.id,
      code: code,
      route: reservation.routeLabel,
      departure: departure ?? DateTime.now(),
    );
  }

  void _stopPolling() {
    _timer?.cancel();
    _timer = null;
    _isPolling = false;
  }

  /// Reinicia el flujo para reintentar el pago tras un rechazo.
  void reset() {
    _stopPolling();
    _payment = null;
    _status = null;
    _transfermovilPending = null;
    _pollAttempts = 0;
    _timedOut = false;
    _error = '';
    _browserOpen = false;
    _awaitingGateway = false;
    notifyListeners();
  }

  // ── Getters de conveniencia ────────────────────────────────────────
  bool get isConfirmed => _status?.isConfirmed ?? false;
  bool get isRejected => _status?.isRejected ?? false;
  bool get isCancelled => _status?.isCancelled ?? false;

  @override
  void dispose() {
    _disposed = true;
    _stopPolling();
    super.dispose();
  }
}