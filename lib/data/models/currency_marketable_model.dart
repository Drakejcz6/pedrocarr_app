import '../../core/utils/json_utils.dart';

/// Monedas comerciables y tasas de cambio del tenant PEDROCARR.
///
/// Respuesta real de `GET /config/currencyMarketable` (sin autenticar):
/// ```json
/// {
///   "meta": {"pagination": {}},
///   "data": {
///     "currencyMarketable": ["EUR", "CUP", "USD"],
///     "exchangeRate": {
///       "baseCurrency": "EUR", "CUP": 1000, "EUR": 1, "USD": 1
///     }
///   }
/// }
/// ```
/// EUR es la moneda **base** del negocio: 1 EUR = 1000 CUP.
class CurrencyMarketableModel {
  /// Monedas que el backend puede procesar (["EUR", "CUP", "USD"]).
  final List<String> marketable;

  /// Moneda base contra la que se expresan las tasas.
  final String baseCurrency;

  /// Mapa moneda → tasa relativa a [baseCurrency] (p. ej. `{"CUP": 1000}`).
  final Map<String, double> rates;

  const CurrencyMarketableModel({
    required this.marketable,
    required this.baseCurrency,
    required this.rates,
  });

  static const CurrencyMarketableModel empty = CurrencyMarketableModel(
    marketable: <String>[],
    baseCurrency: 'EUR',
    rates: <String, double>{},
  );

  bool get hasData => marketable.isNotEmpty && rates.isNotEmpty;

  /// Convierte [amount] desde [from] hacia [to] usando las tasas del
  /// backend (misma fórmula del CurrencyService del sitio oficial:
  /// `amount * rate[to] / rate[from]`).
  double convert(double amount, String from, String to) {
    final f = from.toUpperCase();
    final t = to.toUpperCase();
    if (f == t) return amount;
    final fromRate = rates[f];
    final toRate = rates[t];
    if (fromRate == null || toRate == null || fromRate == 0) return amount;
    return amount * toRate / fromRate;
  }

  factory CurrencyMarketableModel.fromJson(Map<String, dynamic> j) {
    final data = JsonUtils.map(j, ['data']);
    final merged = <String, dynamic>{...j, ...data};

    final rawMarketable = merged['currencyMarketable'];
    final marketable = <String>[];
    if (rawMarketable is List) {
      marketable.addAll(rawMarketable.map((e) => e.toString().toUpperCase()));
    }

    final rawRates = JsonUtils.map(merged, ['exchangeRate']);
    final rates = <String, double>{};
    rawRates.forEach((key, value) {
      if (key == 'baseCurrency') return;
      final parsed = value is num ? value.toDouble() : double.tryParse('$value');
      if (parsed != null && parsed > 0) rates[key.toUpperCase()] = parsed;
    });

    return CurrencyMarketableModel(
      marketable: marketable,
      baseCurrency: JsonUtils.str(rawRates, ['baseCurrency'], 'EUR').toUpperCase(),
      rates: rates,
    );
  }
}
