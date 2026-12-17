import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/price_tag.dart';
import '../../../../data/models/passenger_model.dart';
import '../../../providers/reservation_provider.dart';

/// Paso 5: resumen de todo lo capturado antes de confirmar la reserva.
class Step5ReviewConfirm extends StatelessWidget {
  const Step5ReviewConfirm({super.key, required this.provider});

  final ReservationProvider provider;

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: child,
    );
  }

  Widget _contactRow(TextTheme textTheme, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: AppColors.onSurfaceSecondary),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final trip = provider.wizardTrip;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Revisa y confirma',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Verifica que todo esté correcto antes de confirmar.',
            style: textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          // ── Resumen del viaje ───────────────────────────────────────
          if (trip != null)
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          trip.routeLabel,
                          style: textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      // Total según la composición real del grupo: los
                      // pasajeros clasificados como niños por su fecha
                      // de nacimiento (`technicalTypeAge`, fix H-03)
                      // pagan la tarifa de niño, igual que hará el
                      // backend al crear la reserva.
                      Builder(builder: (context) {
                        final pax = provider.passengers;
                        final children = pax
                            .where((p) =>
                                p.technicalTypeAge ==
                                PassengerModel.technicalTypeChild)
                            .length;
                        final adults = pax.length - children;
                        return PriceTag(
                          amount: trip.totalPriceForGroup(adults, children),
                          currency: trip.currency,
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${DateFormatter.fullDate(trip.departureDate ?? DateTime.now())}'
                    '${trip.departureTime.isNotEmpty ? ' · ${trip.departureTime}' : ''}',
                    style: textTheme.bodySmall
                        ?.copyWith(color: AppColors.onSurfaceSecondary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${provider.passengers.length} '
                    '${provider.passengers.length == 1 ? 'pasajero' : 'pasajeros'} '
                    '· precio por adulto: '
                    '${trip.price.toStringAsFixed(trip.price.truncateToDouble() == trip.price ? 0 : 2)} '
                    '${trip.currency}',
                    style: textTheme.bodySmall
                        ?.copyWith(color: AppColors.onSurfaceTertiary),
                  ),
                ],
              ),
            )
          else
            const SizedBox.shrink(),
          const SizedBox(height: AppSpacing.md),
          // ── Pasajeros ───────────────────────────────────────────────
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Pasajeros',
                  style: textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < provider.passengers.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${i + 1}. ${provider.passengers[i].firstName} '
                                '${provider.passengers[i].lastName}',
                                style: textTheme.bodyMedium,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              'CI ${provider.passengers[i].documentNumber}',
                              style: textTheme.bodySmall
                                  ?.copyWith(color: AppColors.onSurfaceSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '${provider.passengers[i].genre.label}'
                          '${provider.passengers[i].birthDay != null ? ' · Nac.: ${DateFormatter.shortDate(provider.passengers[i].birthDay!)}' : ''}',
                          style: textTheme.bodySmall
                              ?.copyWith(color: AppColors.onSurfaceSecondary),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // ── Contacto ────────────────────────────────────────────────
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Contacto',
                  style: textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.md),
                _contactRow(
                  textTheme,
                  Icons.phone_outlined,
                  'Teléfono',
                  provider.contactPhone.isNotEmpty
                      ? provider.contactPhone
                      : 'Sin teléfono',
                ),
                _contactRow(
                  textTheme,
                  Icons.email_outlined,
                  'Correo',
                  provider.contactEmail.isNotEmpty
                      ? provider.contactEmail
                      : 'Sin correo',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // ── Términos ────────────────────────────────────────────────
          _card(
            child: Row(
              children: <Widget>[
                Icon(
                  provider.acceptTerms
                      ? Icons.check_circle
                      : Icons.cancel_outlined,
                  size: 20,
                  color: provider.acceptTerms
                      ? AppColors.success
                      : AppColors.danger,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    provider.acceptTerms
                        ? 'Términos aceptados'
                        : 'Falta aceptar los términos',
                    style: textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}