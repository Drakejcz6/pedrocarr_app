import 'dart:async';

/// Tarea de sincronización: refresca un conjunto de datos con el servidor.
typedef SyncTask = Future<void> Function();

/// Sincronizador offline.
///
/// Ejecuta todas las tareas registradas (reservas, inicio, etc.) cuando:
///  - se abre la app,
///  - se restablece la conexión,
///  - pasa el intervalo periódico ([bootstrap] de AppDataProvider).
///
/// Así los datos locales se actualizan con lo que cambió en el servidor.
class SyncService {
  SyncService._();

  static final SyncService instance = SyncService._();

  final Map<String, SyncTask> _tasks = {};

  bool _isRunning = false;
  bool get isRunning => _isRunning;

  DateTime? _lastSyncAt;
  DateTime? get lastSyncAt => _lastSyncAt;

  void registerTask(String key, SyncTask task) {
    _tasks[key] = task;
  }

  /// Ejecuta todas las tareas registradas. Nunca lanza: los errores de una
  /// tarea no impiden las demás.
  Future<void> syncAll() async {
    if (_isRunning || _tasks.isEmpty) return;
    _isRunning = true;
    try {
      for (final entry in _tasks.entries) {
        try {
          await entry.value();
        } catch (_) {
          // Una tarea que falle no bloquea el resto.
        }
      }
      _lastSyncAt = DateTime.now();
    } finally {
      _isRunning = false;
    }
  }
}
