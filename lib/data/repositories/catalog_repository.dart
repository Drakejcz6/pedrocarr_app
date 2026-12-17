import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/offline/offline_cache.dart';
import '../models/destination_model.dart';
import '../models/document_type_model.dart';
import '../models/origin_model.dart';
import '../services/catalog_service.dart';

/// Repositorio de catálogos con caché offline: si no hay conexión sirve
/// los orígenes/destinos guardados en el móvil.
class CatalogRepository {
  CatalogRepository._();

  static final CatalogRepository instance = CatalogRepository._();

  final CatalogService _service = CatalogService.instance;
  final OfflineCache _cache = OfflineCache.instance;

  Future<List<OriginModel>> getOrigins() async {
    try {
      final origins = await _service.getOrigins();
      await _cache.saveList(CacheKeys.origins, origins);
      return origins;
    } on ConnectionException {
      final cached = await _cache.readList(CacheKeys.origins);
      if (cached != null) {
        return cached.map(OriginModel.fromJson).toList(growable: false);
      }
      rethrow;
    }
  }

  Future<List<DestinationModel>> getDestinations() async {
    try {
      final destinations = await _service.getDestinations();
      await _cache.saveList(CacheKeys.destinations, destinations);
      return destinations;
    } on ConnectionException {
      final cached = await _cache.readList(CacheKeys.destinations);
      if (cached != null) {
        return cached.map(DestinationModel.fromJson).toList(growable: false);
      }
      rethrow;
    }
  }

  Future<List<DocumentTypeModel>> getDocumentTypes() async {
    try {
      return await _service.getDocumentTypes();
    } on ConnectionException {
      return [DocumentTypeModel.ci];
    }
  }
}
