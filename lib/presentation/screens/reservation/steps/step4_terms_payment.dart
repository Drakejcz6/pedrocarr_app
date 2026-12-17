import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../routes/app_routes.dart';
import '../../../../data/services/currency_config_service.dart';
import '../../../providers/reservation_provider.dart';

/// Paso 4: cómo funcionará el pago y aceptación de términos.
///
/// La pasarela depende de la moneda del viaje (regla del sitio oficial):
/// CUP → come2pay; EUR/USD → Bidaiondo (Visa, Mastercard, Bizum, PayPal…).
class Step4TermsPayment extends StatelessWidget {
  const Step4TermsPayment({super.key, required this.provider});

  final ReservationProvider provider;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final currency = provider.wizardTrip?.currency ?? 'CUP';
    final isInternational =
        CurrencyConfigService.isInternationalCurrency(currency);
    final gatewayName = isInternational ? 'Bidaiondo' : 'come2pay';
    final gatewayDesc = isInternational
        ? 'Al confirmar podrás pagar con Visa, Mastercard, Bizum o PayPal en '
            'un checkout seguro dentro de la app.'
        : 'Al confirmar te llevaremos a la pasarela segura de pago en tu '
            'navegador.';
    final hasTermsError = provider.submitError.isNotEmpty &&
        (provider.submitError.toLowerCase().contains('término') ||
            provider.submitError.toLowerCase().contains('termino'));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Pago y términos',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Cómo funcionará el pago de tu reserva.',
            style: textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          // ── Método de pago ──────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceInput,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: const Icon(
                        Icons.credit_card,
                        color: AppColors.link,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            gatewayName,
                            style: textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            gatewayDesc,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.onSurfaceSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.payments_outlined,
                      size: 18,
                      color: AppColors.link,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Moneda de pago: $currency',
                      style: textTheme.bodySmall
                          ?.copyWith(color: AppColors.onSurfaceSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // ── Términos y condiciones ─────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                InkWell(
                  onTap: provider.toggleTerms,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: provider.acceptTerms,
                          onChanged: (_) => provider.toggleTerms(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          'He leído y acepto los términos y condiciones, y '
                          'confirmo que los datos de los pasajeros son '
                          'correctos.',
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, Routes.terms),
                  child: const Text('Leer términos'),
                ),
                if (hasTermsError) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    provider.submitError,
                    style: textTheme.bodySmall
                        ?.copyWith(color: AppColors.danger),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
