import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/offline/offline_cache.dart';
import '../models/banner_model.dart';
import '../models/destination_model.dart';
import '../services/home_service.dart';

/// Repositorio del inicio con caché offline (banners y destinos populares).
class HomeRepository {
  HomeRepository._();

  static final HomeRepository instance = HomeRepository._();

  final HomeService _service = HomeService.instance;
  final OfflineCache _cache = OfflineCache.instance;

  Future<List<BannerModel>> getBanners() async {
    try {
      final banners = await _service.getBanners();
      // saveList serializa automáticamente objetos con toJson().
      await _cache.saveList(CacheKeys.banners, banners);
      return banners;
    } on ConnectionException {
      final cached = await _cache.readList(CacheKeys.banners);
      if (cached != null) {
        return cached.map(BannerModel.fromJson).toList(growable: false);
      }
      rethrow;
    }
  }

  Future<List<DestinationModel>> getPopularDestinations() async {
    try {
      final destinations = await _service.getPopularDestinations();
      await _cache.saveList(CacheKeys.popularDestinations, destinations);
      return destinations;
    } on ConnectionException {
      final cached = await _cache.readList(CacheKeys.popularDestinations);
      if (cached != null) {
        return cached.map(DestinationModel.fromJson).toList(growable: false);
      }
      rethrow;
    }
  }
}
