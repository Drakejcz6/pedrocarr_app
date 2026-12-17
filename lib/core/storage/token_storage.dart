import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';
import '../../data/models/user_model.dart';

/// Almacenamiento persistente del token de sesión, el usuario, la moneda
/// y el idioma usando SharedPreferences.
///
/// La sesión permanece activa en el móvil: mientras el token exista, el
/// usuario no tiene que volver a iniciar sesión.
class TokenStorage {
  TokenStorage._();

  static final TokenStorage instance = TokenStorage._();

  SharedPreferences? _prefs;

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
  }

  Future<void> saveToken(String token) async {
    await _prefs?.setString(StorageKeys.token, token);
  }

  String? get token => _prefs?.getString(StorageKeys.token);

  bool get hasToken {
    final t = token;
    return t != null && t.isNotEmpty;
  }

  Future<void> saveUser(UserModel user) async {
    await _prefs?.setString(StorageKeys.user, jsonEncode(user.toJson()));
  }

  UserModel? get storedUser {
    final raw = _prefs?.getString(StorageKeys.user);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return UserModel.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveLastLoginAt() async {
    await _prefs?.setString(StorageKeys.lastLogin, DateTime.now().toIso8601String());
  }

  DateTime? get lastLoginAt {
    final raw = _prefs?.getString(StorageKeys.lastLogin);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  // ── Moneda / idioma ───────────────────────────────────────────────
  String get currency => _prefs?.getString(StorageKeys.currency) ?? 'CUP';
  String get language => _prefs?.getString(StorageKeys.language) ?? 'es';

  Future<void> setCurrency(String currency) async {
    await _prefs?.setString(StorageKeys.currency, currency);
  }

  Future<void> setLanguage(String language) async {
    await _prefs?.setString(StorageKeys.language, language);
  }

  /// Limpia SOLO la sesión (se conservan moneda e idioma).
  Future<void> clearSession() async {
    await _prefs?.remove(StorageKeys.token);
    await _prefs?.remove(StorageKeys.user);
    await _prefs?.remove(StorageKeys.lastLogin);
  }
}
