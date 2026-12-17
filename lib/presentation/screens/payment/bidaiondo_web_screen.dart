import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/config/app_theme.dart';

/// Checkout de la pasarela **Bidaiondo** (pagos en EUR/USD).
///
/// `POST /payment-front` responde con `data.url` (acción del formulario) y
/// `data.form` (HTML con inputs ocultos). El sitio web oficial inyecta ese
/// HTML en un `<form>` y lo auto-envía; en la app el mismo formulario se
/// carga en este WebView y se envía automáticamente al abrir.
///
/// Cuando la pasarela redirige de vuelta al dominio de PEDROCARR (o el
/// usuario pulsa "He terminado"), la pantalla se cierra y el
/// [PaymentProvider] empieza a sondear `GET /payment/check-standby/{id}`.
class BidaiondoWebScreen extends StatefulWidget {
  const BidaiondoWebScreen({
    super.key,
    required this.actionUrl,
    required this.formHtml,
    this.amountLabel = '',
  });

  /// Acción del formulario generado por el backend (`data.url`).
  final String actionUrl;

  /// Inputs ocultos generados por el backend (`data.form`).
  final String formHtml;

  /// Texto opcional tipo "59 EUR" para la barra superior.
  final String amountLabel;

  @override
  State<BidaiondoWebScreen> createState() => _BidaiondoWebScreenState();
}

class _BidaiondoWebScreenState extends State<BidaiondoWebScreen> {
  late final WebViewController _controller;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int value) {
            if (mounted) setState(() => _progress = value / 100);
          },
          onNavigationRequest: (NavigationRequest request) {
            final uri = Uri.tryParse(request.url);
            final host = uri?.host ?? '';
            // Vuelta al dominio del negocio → el pago terminó en pasarela;
            // la pantalla de pago arranca el sondeo del estado.
            if (host.contains('pedrocarr.com') && mounted) {
              Navigator.of(context).pop();
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(_buildCheckoutHtml());
  }

  /// Documento intermedio con el formulario del backend. Reproduce el
  /// comportamiento del sitio oficial: `<form>` con los inputs ocultos
  /// y auto-envío por POST hacia [BidaiondoWebScreen.actionUrl].
  String _buildCheckoutHtml() {
    final sanitizedAction = widget.actionUrl
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport"
        content="width=device-width, initial-scale=1, maximum-scale=1">
  <style>
    body { margin: 0; background: #0f1629;
           font-family: -apple-system, Roboto, sans-serif; }
    .msg { color: #b8c4dd; font-size: 14px; text-align: center;
           margin-top: 45vh; }
  </style>
</head>
<body>
  <form id="pay" method="POST" action="$sanitizedAction">
    ${widget.formHtml}
  </form>
  <p class="msg">Conectando con la pasarela segura…</p>
  <script>
    window.addEventListener('load', function() {
      setTimeout(function() {
        var f = document.getElementById('pay');
        if (f) { f.submit(); }
      }, 250);
    });
  </script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceHeader,
        foregroundColor: AppColors.onSurface,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Pago seguro · Bidaiondo',
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (widget.amountLabel.isNotEmpty)
              Text(
                widget.amountLabel,
                style: textTheme.labelMedium
                    ?.copyWith(color: AppColors.onSurfaceSecondary),
              ),
          ],
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('He terminado'),
            ),
          ),
        ],
        bottom: _progress < 1.0
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.primary,
                  backgroundColor: AppColors.outline,
                ),
              )
            : null,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
