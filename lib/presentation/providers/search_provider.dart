import 'package:flutter/foundation.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/destination_model.dart';
import '../../data/models/origin_model.dart';
import '../../data/models/search_request_model.dart';
import '../../data/models/trip_model.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/search_repository.dart';

/// Formulario de búsqueda + resultados (con caché offline por consulta).
class SearchProvider extends ChangeNotifier {
  SearchProvider();

  final CatalogRepository _catalogRepository = CatalogRepository.instance;
  final SearchRepository _searchRepository = SearchRepository.instance;

  // ── Catálogos ─────────────────────────────────────────────────────
  List<OriginModel> _origins = [];
  List<OriginModel> get origins => _origins;

  List<DestinationModel> _destinations = [];
  List<DestinationModel> get destinations => _destinations;

  bool _isLoadingCatalogs = false;
  bool get isLoadingCatalogs => _isLoadingCatalogs;

  bool _catalogsFromCache = false;
  bool get catalogsFromCache => _catalogsFromCache;

  String _catalogError = '';
  String get catalogError => _catalogError;

  // ── Formulario ─────────────────────────────────────────────────────
  int? _originId;
  int? get originId => _originId;
  String _originName = '';
  String get originName => _originName;

  int? _destinationId;
  int? get destinationId => _destinationId;
  String _destinationName = '';
  String get destinationName => _destinationName;

  DateTime? _travelDate;
  DateTime? get travelDate => _travelDate;

  int _adults = 1;
  final List<int> _childrenAges = <int>[];

  int get adults => _adults;

  /// Edades de los niños (2–11) del grupo; no modificable desde fuera.
  List<int> get childrenAges => List<int>.unmodifiable(_childrenAges);

  /// Total de pasajeros del formulario (adultos + niños).
  int get passengers => _adults + _childrenAges.length;

  // ── Resultados ─────────────────────────────────────────────────────
  SearchRequestModel? _currentRequest;
  SearchRequestModel? get currentRequest => _currentRequest;

  List<TripModel> _results = [];
  List<TripModel> get results => _results;

  bool _isSearching = false;
  bool get isSearching => _isSearching;

  bool _resultsFromCache = false;
  bool get resultsFromCache => _resultsFromCache;

  String _searchError = '';
  String get searchError => _searchError;

  bool _hasSearched = false;
  bool get hasSearched => _hasSearched;

  TripModel? _selectedTrip;
  TripModel? get selectedTrip => _selectedTrip;

  // ── Catálogos ─────────────────────────────────────────────────────
  Future<void> loadCatalogs() async {
    _isLoadingCatalogs = true;
    _catalogError = '';
    notifyListeners();
    try {
      final results =
          await Future.wait<dynamic>([_catalogRepository.getOrigins(), _catalogRepository.getDestinations()]);
      _origins = results[0] as List<OriginModel>;
      _destinations = results[1] as List<DestinationModel>;
      _catalogsFromCache = false;
    } on ConnectionException catch (e) {
      _catalogError = e.message;
      _catalogsFromCache = true;
    } catch (e) {
      _catalogError = friendlyError(e);
    } finally {
      _isLoadingCatalogs = false;
      notifyListeners();
    }
  }

  // ── Formulario ─────────────────────────────────────────────────────
  void setOrigin(OriginModel origin) {
    _originId = origin.id;
    _originName = origin.name;
    notifyListeners();
  }

  void setDestination(DestinationModel destination) {
    _destinationId = destination.id;
    _destinationName = destination.name;
    notifyListeners();
  }

  void setDate(DateTime date) {
    _travelDate = date;
    notifyListeners();
  }

  /// Actualiza la composición del grupo: [adults] (mínimo 1) y las
  /// edades de los niños (2–11). El total se limita a 6 recortando
  /// niños de más, igual que el picker.
  void setPassengers(int adults, {List<int> childrenAges = const <int>[]}) {
    _adults = adults.clamp(1, 6).toInt();
    final room = 6 - _adults;
    _childrenAges
      ..clear()
      ..addAll(childrenAges.take(room));
    notifyListeners();
  }

  /// Intercambia origen y destino si ambos existen.
  void swapOriginDestination() {
    if (_originId == null || _destinationId == null) return;
    final origin = _origins.where((o) => o.id == _originId).firstOrNull;
    final destination = _destinations.where((d) => d.id == _destinationId).firstOrNull;
    if (origin != null && destination != null) {
      _originId = destination.id;
      _originName = destination.name;
      _destinationId = origin.id;
      _destinationName = origin.name;
      notifyListeners();
    }
  }

  bool get canSearch =>
      _originId != null &&
      _destinationId != null &&
      _originId != _destinationId &&
      _travelDate != null;

  // ── Búsqueda ───────────────────────────────────────────────────────
  Future<bool> search({String currency = 'CUP'}) async {
    if (!canSearch) return false;
    final request = SearchRequestModel(
      originId: _originId!,
      originName: _originName,
      destinationId: _destinationId!,
      destinationName: _destinationName,
      date: _travelDate!,
      adults: _adults,
      childrenAges: _childrenAges,
      currency: currency,
    );
    _currentRequest = request;
    _isSearching = true;
    _searchError = '';
    _resultsFromCache = false;
    notifyListeners();
    try {
      _results = await _searchRepository.search(request);
      _hasSearched = true;
      return true;
    } on ConnectionException catch (e) {
      _searchError = e.message;
      _hasSearched = true;
      return false;
    } catch (e) {
      _searchError = friendlyError(e);
      return false;
    } finally {
      _isSearching = false;
      notifyListeners();
    }
  }

  void selectTrip(TripModel trip) {
    _selectedTrip = trip;
    notifyListeners();
  }

  void clearResults() {
    _results = [];
    _hasSearched = false;
    _searchError = '';
    notifyListeners();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}