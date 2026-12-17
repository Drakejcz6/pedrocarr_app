import 'package:dio/dio.dart';

import '../../core/config/api_config.dart';
import '../../core/network/dio_client.dart';
import '../models/currency_marketable_model.dart';
import '../models/trip_model.dart';

/// Configuración de monedas del tenant PEDROCARR.
///
/// `GET /config/currencyMarketable` (público, verificado en vivo) expone:
///  - `currencyMarketable`: monedas negociables → `["EUR", "CUP", "USD"]`.
///  - `exchangeRate`: tasas con **EUR como moneda base** →
///    `{"baseCurrency":"EUR","CUP":1000,"EUR":1,"USD":1}`.
///
/// El sitio oficial consulta este recurso al arrancar y cuando el usuario
/// cambia de moneda; aquí se usa para etiquetar precios en EUR/CUP y para
/// saber si una reserva se paga en come2pay (CUP) o Bidaiondo (EUR/USD).
class CurrencyConfigService {
  CurrencyConfigService._();

  static final CurrencyConfigService instance = CurrencyConfigService._();

  Dio get _dio => DioClient.dio;

  CurrencyMarketableModel _cached = CurrencyMarketableModel.empty;
  CurrencyMarketableModel get cached => _cached;

  /// Descarga (o reutiliza) la configuración de monedas.
  ///
  /// Los errores de red llegan ya convertidos a [ApiException] /
  /// [ConnectionException] por `ErrorInterceptor`.
  Future<CurrencyMarketableModel> fetch({bool force = false}) async {
    if (!force && _cached.hasData) return _cached;
    final response = await _dio.get(ApiConfig.currencyMarketable);
    final data = response.data;
    if (data is Map) {
      final parsed =
          CurrencyMarketableModel.fromJson(Map<String, dynamic>.from(data));
      if (parsed.hasData) {
        _cached = parsed;
        return parsed;
      }
    }
    return _cached;
  }

  /// Convierte un importe entre monedas usando las tasas del backend.
  /// Si la configuración aún no está disponible devuelve [amount].
  Future<double> convert(
    double amount,
    String from,
    String to,
  ) async {
    final config = await fetch();
    return config.convert(amount, from, to);
  }

  /// Convierte la lista de precios de los viajes de CUP a [to].
  ///
  /// VERIFICADO EN VIVO: `search-front` devuelve los precios SIEMPRE en
  /// CUP (independiente del `currency` del payload o de la cabecera), por
  /// lo que la conversión a EUR/USD para la UI se hace aquí, en el
  /// cliente, con el `exchangeRate` oficial (base EUR: 1 EUR = 1000 CUP,
  /// 1 USD = 1 EUR). Si la configuración no está disponible se devuelven
  /// los viajes sin convertir (mejor mostrar el precio real en CUP que
  /// uno inventado).
  Future<List<TripModel>> convertTrips(List<TripModel> trips,
      {required String to}) async {
    final target = to.toUpperCase();
    if (target == 'CUP' || trips.isEmpty) return trips;
    try {
      final config = await fetch();
      if (!config.hasData) return trips;
      return trips
          .map((t) => t.withConvertedPrice(
                config.convert(t.price, 'CUP', target),
                target,
              ))
          .toList(growable: false);
    } catch (_) {
      return trips;
    }
  }

  /// ¿La reserva se paga con la pasarela internacional Bidaiondo?
  /// Regla del sitio oficial: CUP → come2pay; EUR/USD → Bidaiondo.
  static bool isInternationalCurrency(String currency) =>
      currency.toUpperCase() != 'CUP';
}
