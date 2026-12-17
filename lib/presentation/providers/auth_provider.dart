import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/network/api_exception.dart';
import '../../core/storage/session_manager.dart';
import '../../core/storage/token_storage.dart';
import '../../data/models/auth_response_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';

/// Autenticación, sesión persistente, moneda e idioma.
///
/// La sesión se restaura sola al abrir la app (la sesión permanece
/// activa en el móvil) y se invalida automáticamente ante un 401.
class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
      : _repository = repository ?? AuthRepository.instance {
    _sessionSub = SessionManager.instance.events.listen(_onSessionEvent);
  }

  final AuthRepository _repository;

  // ── Estado ────────────────────────────────────────────────────────
  UserModel? _user;
  UserModel? get user => _user;

  bool _isLoggedIn = false;
  bool get isLoggedIn => _isLoggedIn;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String _error = '';
  String get error => _error;
  bool get hasError => _error.isNotEmpty;

  /// Errores por campo devueltos por la API (`errors[].field/title`).
  Map<String, String> _fieldErrors = {};
  Map<String, String> get fieldErrors => _fieldErrors;

  String _currency = TokenStorage.instance.currency;
  String get currency => _currency;

  String _language = TokenStorage.instance.language;
  String get language => _language;

  StreamSubscription<SessionEvent>? _sessionSub;

  // ── Restaurar sesión (splash) ────────────────────────────────────
  /// Restaura la sesión desde el almacenamiento local.
  ///
  /// **No bloquea** en la red: usa el token y el usuario cacheados para
  /// determinar `isLoggedIn` de forma inmediata, y refresca el perfil
  /// **de verdad en segundo plano** (fire-and-forget). Si el backend
  /// tarda o falla, la sesión sigue activa con los datos cacheados.
  ///
  /// Antes: `await _repository.profile()` bloqueaba `restoreSession()`
  /// → bloqueaba `Future.wait` del SplashScreen → el splash se quedaba
  /// "colgado" en el logo PEDROCARR durante todo el `receiveTimeout`
  /// de Dio (30 s por defecto) cuando el backend era inalcanzable
  /// (FlutLab web / sin conexión).
  Future<void> restoreSession() async {
    final session = SessionManager.instance;
    _currency = session.currency;
    _language = session.language;
    if (session.isLoggedIn) {
      _user = session.currentUser ?? UserModel.empty();
      _isLoggedIn = true;
      notifyListeners();
      // Fire-and-forget real: no `await`.
      unawaited(_refreshProfileInBackground());
    }
  }

  /// Refresca el perfil en segundo plano. Silencioso ante errores:
  /// - Error de red: se conserva el usuario cacheado.
  /// - 401: el ErrorInterceptor ya llamó a `forceLogout()`, que emite
  ///   `loggedOut` y `_onSessionEvent` pondrá `_isLoggedIn = false`.
  Future<void> _refreshProfileInBackground() async {
    try {
      final profile = await _repository.profile();
      if (profile != null) {
        _user = profile;
        await SessionManager.instance.updateProfile(profile);
        notifyListeners();
      }
    } catch (e) {
      // Silencioso: la sesión sigue válida con los datos cacheados.
      // No tocamos `_error` para no ensuciar la UI con un error de
      // refresco que el usuario no ha provocado.
      debugPrint('⚠️ profile refresh failed: $e');
    }
  }

  void _onSessionEvent(SessionEvent event) {
    if (event == SessionEvent.loggedOut) {
      _isLoggedIn = false;
      _user = null;
      notifyListeners();
    }
  }

  // ── Login ─────────────────────────────────────────────────────────
  Future<bool> login(String email, String password) async {
    _startRequest();
    try {
      final AuthResponseModel auth = await _repository.login(email, password);
      await SessionManager.instance.onLogin(auth);
      _user = auth.user ?? UserModel.empty();
      _isLoggedIn = true;
      _error = '';
      _fieldErrors = {};
      return true;
    } on ApiException catch (e) {
      _error = e.friendlyMessage;
      _fieldErrors = Map<String, String>.from(e.fieldErrors);
      return false;
    } on ConnectionException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ── Registro ──────────────────────────────────────────────────────
  Future<bool> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    String phone = '',
    String documentNumber = '',
    String genre = '',
  }) async {
    _startRequest();
    try {
      await _repository.register(
        firstName: firstName,
        lastName: lastName,
        email: email,
        password: password,
        phone: phone,
        documentNumber: documentNumber,
        genre: genre,
      );
      _error = '';
      _fieldErrors = {};
      return true;
    } on ApiException catch (e) {
      _error = e.friendlyMessage;
      _fieldErrors = Map<String, String>.from(e.fieldErrors);
      return false;
    } on ConnectionException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ── Recuperar contraseña (legacy) ─────────────────────────────────
  Future<bool> forgotPassword(String email) async {
    _startRequest();
    try {
      await _repository.forgotPassword(email);
      _error = '';
      return true;
    } on ApiException catch (e) {
      _error = e.friendlyMessage;
      return false;
    } on ConnectionException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ── Recuperar contraseña (flujo de 2 pasos - Stitch v2) ───────────

  Future<bool> requestResetCode(String email) async {
    _startRequest();
    try {
      await _repository.requestResetCode(email);
      _error = '';
      _fieldErrors = {};
      return true;
    } on ApiException catch (e) {
      _error = e.statusCode == 404
          ? 'No encontramos una cuenta con ese correo.'
          : e.friendlyMessage;
      _fieldErrors = Map<String, String>.from(e.fieldErrors);
      return false;
    } on ConnectionException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resendResetCode(String email) async {
    _startRequest();
    try {
      await _repository.resendResetCode(email);
      _error = '';
      return true;
    } on ApiException catch (e) {
      _error = e.friendlyMessage;
      return false;
    } on ConnectionException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resetPassword(
      String email, String pin, String newPassword) async {
    _startRequest();
    try {
      final session = await _repository.validateResetCode(email, pin);
      if (session == null) {
        _error = 'El código no pudo verificarse. Revisa el PIN e '
            'inténtalo de nuevo.';
        _fieldErrors = {'pin': _error};
        return false;
      }
      await _repository.updatePassword(newPassword);
      _error = '';
      _fieldErrors = {};
      _user = session.user ?? UserModel.empty();
      _isLoggedIn = true;
      return true;
    } on ApiException catch (e) {
      _error = e.friendlyMessage;
      _fieldErrors = Map<String, String>.from(e.fieldErrors);
      return false;
    } on ConnectionException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = friendlyError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ── Cerrar sesión ─────────────────────────────────────────────────
  Future<void> logout() async {
    await SessionManager.instance.logout();
    _isLoggedIn = false;
    _user = null;
    notifyListeners();
  }

  // ── Preferencias ──────────────────────────────────────────────────
  Future<void> setCurrency(String currency) async {
    _currency = currency;
    await TokenStorage.instance.setCurrency(currency);
    notifyListeners();
  }

  Future<void> setLanguage(String language) async {
    _language = language;
    await TokenStorage.instance.setLanguage(language);
    notifyListeners();
  }

  DateTime? get lastLoginAt => SessionManager.instance.lastLoginAt;

  // ── Helpers ───────────────────────────────────────────────────────
  void _startRequest() {
    _isLoading = true;
    _error = '';
    _fieldErrors = {};
    notifyListeners();
  }

  void clearError() {
    _error = '';
    _fieldErrors = {};
    notifyListeners();
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    super.dispose();
  }
}
