import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Monitor de conectividad. Emite cambios de red y eventos de
/// "conexión restablecida" que activan la sincronización.
class ConnectivityService {
  ConnectivityService._();

  static final ConnectivityService instance = ConnectivityService._();

  final Connectivity _connectivity = Connectivity();

  bool _isOnline = true;
  bool get isOnline => _isOnline;

  final StreamController<bool> _statusController = StreamController<bool>.broadcast();

  /// Emite `true`/`false` en cada cambio de conectividad.
  Stream<bool> get onStatusChanged => _statusController.stream;

  /// Emite un evento cada vez que se restablece la conexión.
  Stream<bool> get onReconnected =>
      onStatusChanged.distinct().where((online) => online);

  Future<void> init() async {
    _isOnline = await checkOnline();
    _statusController.add(_isOnline);
    _connectivity.onConnectivityChanged.listen((results) {
      final online = !results.contains(ConnectivityResult.none);
      if (online != _isOnline) {
        _isOnline = online;
        _statusController.add(online);
      }
    });
  }

  Future<bool> checkOnline() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return !results.contains(ConnectivityResult.none);
    } catch (_) {
      return _isOnline;
    }
  }
}
