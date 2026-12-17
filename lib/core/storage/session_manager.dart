import 'dart:async';

import 'token_storage.dart';
import '../../data/models/auth_response_model.dart';
import '../../data/models/user_model.dart';

enum SessionEvent { loggedIn, loggedOut }

/// Gestor central de la sesión de usuario.
///
/// La sesión se restaura automáticamente desde [TokenStorage] al abrir la
/// app (splash), y ante un 401 se cierra y se emite [SessionEvent.loggedOut]
/// para que la UI lleve al usuario al login.
class SessionManager {
  SessionManager._();

  static final SessionManager instance = SessionManager._();

  TokenStorage get _storage => TokenStorage.instance;

  final StreamController<SessionEvent> _events = StreamController<SessionEvent>.broadcast();
  Stream<SessionEvent> get events => _events.stream;

  // ── Estado ────────────────────────────────────────────────────────
  bool get isLoggedIn => _storage.hasToken;
  bool get isLoggedOut => !isLoggedIn;

  UserModel? get currentUser => _storage.storedUser;
  String get currency => _storage.currency;
  String get language => _storage.language;
  DateTime? get lastLoginAt => _storage.lastLoginAt;

  // ── Acciones ──────────────────────────────────────────────────────
  Future<void> onLogin(AuthResponseModel auth) async {
    await _storage.saveToken(auth.token);
    final user = auth.user;
    if (user != null) await _storage.saveUser(user);
    await _storage.saveLastLoginAt();
    _events.add(SessionEvent.loggedIn);
  }

  /// Cierre de sesión manual (lo navega la pantalla que lo invoca).
  Future<void> logout() async {
    await _clear();
    _events.add(SessionEvent.loggedOut);
  }

  /// Cierre de sesión forzado por un 401. La UI (MainShell) escucha el
  /// evento y redirige al login automáticamente.
  void forceLogout() {
    if (isLoggedOut) return;
    _storage.clearSession();
    _events.add(SessionEvent.loggedOut);
  }

  Future<void> _clear() => _storage.clearSession();

  Future<void> updateProfile(UserModel user) => _storage.saveUser(user);
}
