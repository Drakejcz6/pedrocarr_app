import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/search_request_model.dart';
import '../../data/models/trip_model.dart';

/// Caché offline de la app.
///
/// Persiste en `SharedPreferences` respuestas de red para mostrarlas
/// cuando no hay conexión. Dos tipos de API:
///
/// 1. **Genérica** (`saveList` / `readList` / `clearList`): guarda
///    cualquier lista de modelos serializables a JSON. La usan
///    `reservation_repository.dart`, `home_repository.dart`, etc.
/// 2. **Específica de búsqueda** (`saveSearchResults` /
///    `getSearchResults`): incluye la clave compuesta (origen, destino,
///    fecha, pax, moneda) y metadatos (`saved_at`, `currency`).
///
/// Convención de claves: las claves propias de la caché llevan
/// prefijo `cache_` para poder limpiarlas sin tocar las de sesión
/// (`token`, `user`, `currency`, `language`).
///
/// Patrón de uso:
/// ```dart
/// // En main() o bootstrap():
/// final prefs = await SharedPreferences.getInstance();
/// await OfflineCache.instance.init(prefs);
///
/// // En un repositorio:
/// await OfflineCache.instance.saveList(StorageKeys.reservations, reservations);
/// final raw = await OfflineCache.instance.readList(StorageKeys.reservations);
/// final cached = raw?.map(ReservationModel.fromJson).toList();
/// ```
class OfflineCache {
  OfflineCache._();

  static final OfflineCache instance = OfflineCache._();

  // ── Claves internas ───────────────────────────────────────────────
  static const String _kSearchIndex = 'cache_search_index';

  SharedPreferences? _prefs;

  /// Inicializa la caché con la instancia de `SharedPreferences`.
  ///
  /// Debe llamarse una vez antes de usar la caché (en `main()` o en
  /// `AppDataProvider.bootstrap`). Los métodos son tolerantes a que
  /// `init` no se haya llamado: hacen no-op y devuelven `null` en las
  /// lecturas.
  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
  }

  /// `true` si `init` ya fue llamado y la caché está operativa.
  bool get isReady => _prefs != null;

  // ═════════════════════════════════════════════════════════════════
  //  API GENÉRICA — listas de modelos
  // ═════════════════════════════════════════════════════════════════

  /// Guarda una lista de objetos como JSON en [key].
  ///
  /// Acepta dos formas de elementos:
  ///  - **`Map<String, dynamic>`** (ya serializados): se guardan tal cual.
  ///  - **Cualquier objeto con método `toJson()`** (modelos): se
  ///    serializa automáticamente.
  ///
  /// Ejemplos:
  /// ```dart
  /// await cache.saveList(StorageKeys.reservations, reservations); // List<ReservationModel>
  /// await cache.saveList(StorageKeys.banners, banners);           // List<BannerModel>
  /// await cache.saveList('x', [{'a': 1}, {'a': 2}]);              // List<Map>
  /// ```
  ///
  /// Si [key] es `null` o vacío, no hace nada. Si `_prefs` no está
  /// inicializado, no hace nada (silencioso).
  Future<void> saveList(String key, List<dynamic> items) async {
    if (_prefs == null || key.isEmpty) return;
    final serialized = <Map<String, dynamic>>[];
    for (final e in items) {
      if (e == null) continue;
      if (e is Map) {
        serialized.add(Map<String, dynamic>.from(e));
        continue;
      }
      // Intenta invocar `.toJson()` dinámicamente (modelos).
      try {
        final dynamic result = (e as dynamic).toJson();
        if (result is Map) {
          serialized.add(Map<String, dynamic>.from(result));
        }
      } catch (_) {
        // Item no serializable: se omite silenciosamente para no
        // romper toda la lista por un elemento mal formado.
      }
    }
    await _prefs!.setString(key, jsonEncode(serialized));
  }

  /// Lee una lista de mapas JSON de [key].
  ///
  /// Devuelve `null` si no hay caché, `_prefs` no está inicializado o
  /// el JSON está corrupto. Devuelve `List<Map<String, dynamic>>`
  /// (posiblemente vacía) si la caché existe y es válida.
  ///
  /// El caller debe convertir cada mapa al modelo:
  /// ```dart
  /// final raw = await cache.readList(StorageKeys.reservations);
  /// final cached = raw?.map(ReservationModel.fromJson).toList() ?? [];
  /// ```
  Future<List<Map<String, dynamic>>?> readList(String key) async {
    if (_prefs == null || key.isEmpty) return null;
    final raw = _prefs!.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    } catch (_) {
      return null;
    }
  }

  /// Borra una clave concreta de la caché.
  Future<void> clearList(String key) async {
    if (_prefs == null || key.isEmpty) return;
    await _prefs!.remove(key);
  }

  // ═════════════════════════════════════════════════════════════════
  //  BÚSQUEDA — caché por consulta (clave compuesta)
  // ═════════════════════════════════════════════════════════════════

  /// Guarda los resultados de una búsqueda para uso offline.
  ///
  /// La clave incluye origen, destino, fecha, pasajeros y moneda para
  /// que distintas búsquedas no se pisen entre sí.
  Future<void> saveSearchResults(
    SearchRequestModel request,
    List<TripModel> trips,
  ) async {
    if (_prefs == null) return;
    final key = _searchKey(request);
    final payload = <String, dynamic>{
      'trips': trips.map((t) => t.toJson()).toList(growable: false),
      'saved_at': DateTime.now().toIso8601String(),
      'currency': request.currency,
      'count': trips.length,
    };
    await _prefs!.setString(key, jsonEncode(payload));

    // Actualiza el índice de claves de búsqueda para limpieza sin
    // recorrer todas las claves de SharedPreferences.
    final index = await _getSearchIndex();
    if (!index.contains(key)) {
      index.add(key);
      await _prefs!.setStringList(_kSearchIndex, index);
    }
  }

  /// Lee los resultados cacheados de una búsqueda.
  ///
  /// Devuelve `null` si no hay caché (o el JSON está corrupto).
  /// Devuelve `List<TripModel>` (posiblemente vacía) si la caché existe.
  ///
  /// ⚠️ Para que el timeline de paradas sobreviva al round-trip,
  /// `TripModel.fromJson` debe leer `stops` del JSON cuando `Schedules`
  /// no esté presente (ver fix en `trip_model.dart`).
  Future<List<TripModel>?> getSearchResults(
    SearchRequestModel request,
  ) async {
    if (_prefs == null) return null;
    final key = _searchKey(request);
    final raw = _prefs!.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final tripsRaw = decoded['trips'];
      if (tripsRaw is! List) return null;
      final currency = decoded['currency']?.toString() ?? request.currency;
      return tripsRaw
          .whereType<Map>()
          .map((e) => TripModel.fromJson(
                Map<String, dynamic>.from(e),
                currency: currency,
              ))
          .toList(growable: false);
    } catch (_) {
      return null;
    }
  }

  /// Borra los resultados cacheados de una búsqueda concreta.
  Future<void> clearSearchResults(SearchRequestModel request) async {
    if (_prefs == null) return;
    final key = _searchKey(request);
    await _prefs!.remove(key);
    final index = await _getSearchIndex();
    index.remove(key);
    if (index.isEmpty) {
      await _prefs!.remove(_kSearchIndex);
    } else {
      await _prefs!.setStringList(_kSearchIndex, index);
    }
  }

  /// Borra TODAS las búsquedas cacheadas.
  Future<void> clearAllSearchResults() async {
    if (_prefs == null) return;
    final index = await _getSearchIndex();
    for (final key in index) {
      await _prefs!.remove(key);
    }
    await _prefs!.remove(_kSearchIndex);
  }

  // ═════════════════════════════════════════════════════════════════
  //  LIMPIEZA
  // ═════════════════════════════════════════════════════════════════

  /// Borra todas las claves propias de la caché (prefijo `cache_*`).
  ///
  /// NO toca claves de sesión (`token`, `user`, `currency`, `language`,
  /// `last_login`) ni otras claves ajenas a la caché.
  ///
  /// Si tus repositorios usan claves sin prefijo `cache_` (p. ej.
  /// `StorageKeys.reservations`), esas NO se borran con este método.
  /// Usa [clearKeys] con la lista explícita.
  Future<void> clearAll() async {
    if (_prefs == null) return;
    final keys = _prefs!.getKeys().toList();
    for (final k in keys) {
      if (k.startsWith('cache_')) {
        await _prefs!.remove(k);
      }
    }
  }

  /// Borra las claves indicadas (para limpieza selectiva).
  ///
  /// Ejemplo:
  /// ```dart
  /// await cache.clearKeys([
  ///   StorageKeys.reservations,
  ///   StorageKeys.banners,
  ///   StorageKeys.homeDestinations,
  /// ]);
  /// ```
  Future<void> clearKeys(Iterable<String> keys) async {
    if (_prefs == null) return;
    for (final k in keys) {
      if (k.isNotEmpty) await _prefs!.remove(k);
    }
  }

  // ═════════════════════════════════════════════════════════════════
  //  HELPERS INTERNOS
  // ═════════════════════════════════════════════════════════════════

  /// Clave estable de una búsqueda.
  ///
  /// Formato: `cache_search_{originId}_{destId}_{YYYYMMDD}_{pax}_{CUR}`
  String _searchKey(SearchRequestModel r) {
    final y = r.date.year.toString().padLeft(4, '0');
    final m = r.date.month.toString().padLeft(2, '0');
    final d = r.date.day.toString().padLeft(2, '0');
    return 'cache_search_${r.originId}_${r.destinationId}_'
        '${y}${m}${d}_${r.passengers}_${r.currency.toUpperCase()}';
  }

  Future<List<String>> _getSearchIndex() async {
    if (_prefs == null) return <String>[];
    return _prefs!.getStringList(_kSearchIndex) ?? <String>[];
  }
}
