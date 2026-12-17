/// Catálogo de métodos de pago de la pasarela **Bidaiondo** (EUR/USD),
/// extraído del bundle oficial de www.pedrocarr.com.
///
/// `POST /bidaiondo-url-cards` con `{amount, moneda}` devuelve el
/// subconjunto de [apiValue] válido para ese importe; la UI muestra las
/// etiquetas en el orden exacto del sitio web (`mastercard` primero, etc.).
class PaymentMethodModel {
  final String apiValue;
  final String label;

  const PaymentMethodModel(this.apiValue, this.label);

  /// Etiquetas oficiales del bundle (mapa `Tt` de la web).
  static const Map<String, String> _labels = <String, String>{
    'come2pay': 'Come2Pay',
    'mastercard': 'Mastercard',
    'american-express': 'American Express',
    'visa': 'Visa',
    'jcb': 'JCB',
    'dinners': 'Dinners',
    'maestro': 'Maestro',
    'bizum': 'Bizum',
    'unionPay': 'UnionPay',
    'paypal': 'PayPal',
    'crypto': 'Crypto',
    'gPay': 'GPay',
    'discover': 'Discover',
    'virtual': 'Virtual',
    'enzona': 'Enzona',
    'peopleGoTo': 'Tarjetas Internacionales',
    'transfermovil': 'Transfermóvil',
  };

  /// Orden oficial del sitio web (`bidaiondo-url-cards` + filtro de tarjetas).
  static const List<PaymentMethodModel> bidaiondoCatalog = <PaymentMethodModel>[
    PaymentMethodModel('mastercard', 'Mastercard'),
    PaymentMethodModel('american-express', 'American Express'),
    PaymentMethodModel('visa', 'Visa'),
    PaymentMethodModel('jcb', 'JCB'),
    PaymentMethodModel('dinners', 'Diners Club'),
    PaymentMethodModel('maestro', 'Maestro'),
    PaymentMethodModel('bizum', 'Bizum'),
    PaymentMethodModel('unionPay', 'UnionPay'),
    PaymentMethodModel('paypal', 'PayPal'),
    PaymentMethodModel('crypto', 'Crypto'),
    PaymentMethodModel('gPay', 'G Pay'),
    PaymentMethodModel('discover', 'Discover'),
    PaymentMethodModel('virtual', 'Virtual'),
  ];

  /// Filtra el catálogo oficial conservando solo los métodos aceptados
  /// que devuelva el backend para ese importe/moneda.
  static List<PaymentMethodModel> accepted(List<String> apiValues) {
    final set = apiValues.map((v) => v.toLowerCase()).toSet();
    if (set.isEmpty) return const <PaymentMethodModel>[];
    return bidaiondoCatalog
        .where((m) => set.contains(m.apiValue))
        .toList(growable: false);
  }

  /// Los métodos de pago internacionales (distintos de come2pay /
  /// transfermovil / enzona) se procesan por la pasarela Bidaiondo.
  static bool isBidaiondoMethod(String method) {
    switch (method) {
      case 'visa':
      case 'mastercard':
      case 'american-express':
      case 'dinners':
      case 'jcb':
      case 'maestro':
      case 'iupay':
      case 'electron':
      case 'bizum':
      case 'discover':
      case 'virtual':
      case 'unionPay':
      case 'paypal':
      case 'crypto':
      case 'gPay':
        return true;
      default:
        return false;
    }
  }

  /// ── Contrato de `POST /payment` del sitio oficial ──────────────────

  /// Pasarela que procesa cada método (mapa `getGateway` de la web).
  static String gatewayFor(String method) {
    switch (method) {
      case 'visa':
      case 'mastercard':
      case 'american-express':
      case 'dinners':
      case 'jcb':
      case 'maestro':
      case 'iupay':
      case 'electron':
      case 'bizum':
      case 'discover':
      case 'virtual':
      case 'unionPay':
      case 'paypal':
      case 'crypto':
      case 'gPay':
        return 'bidaiondo';
      case 'transfermovil':
        return 'transfermovil';
      case 'enzona':
      case 'enzona-mlc':
        return 'enzona';
      case 'come2pay':
        return 'come2pay';
      case 'peopleGoTo':
        return 'peopleGoTo';
      default:
        return '';
    }
  }

  /// Índice `amex` que la web envía para los métodos Bidaiondo
  /// (mapa `BIDAIONDO_AMEX` del bundle: "american-express":1, visa:2, ...).
  static int amexIndex(String method) {
    switch (method) {
      case 'american-express':
        return 1;
      case 'visa':
        return 2;
      case 'mastercard':
        return 3;
      case 'dinners':
        return 4;
      case 'jcb':
        return 5;
      case 'maestro':
        return 6;
      case 'virtual':
        return 8;
      case 'bizum':
        return 9;
      case 'discover':
        return 11;
      case 'unionPay':
        return 12;
      case 'paypal':
        return 13;
      case 'crypto':
        return 14;
      case 'gPay':
        return 15;
      default:
        return 0;
    }
  }

  /// Etiqueta oficial del método (mapa `_labels` del bundle).
  static String labelOf(String method) =>
      _labels[method] ?? method;
}
