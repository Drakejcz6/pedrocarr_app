import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/price_tag.dart';
import '../../../providers/reservation_provider.dart';

/// Paso 1: resumen del viaje seleccionado y cantidad de pasajeros.
class Step1TripDetails extends StatelessWidget {
  const Step1TripDetails({super.key, required this.provider});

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

  Widget _infoRow(TextTheme textTheme, IconData icon, String label, String value) {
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
    final trip = provider.wizardTrip;
    if (trip == null) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Confirma tu viaje',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Revisa la salida y la cantidad de pasajeros.',
            style: textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          // ── Tarjeta del viaje ──────────────────────────────────────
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
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    PriceTag(amount: trip.totalPrice, currency: trip.currency),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _infoRow(
                  textTheme,
                  Icons.calendar_today_outlined,
                  'Fecha',
                  DateFormatter.fullDate(trip.departureDate ?? DateTime.now()),
                ),
                _infoRow(
                  textTheme,
                  Icons.schedule,
                  'Salida',
                  trip.departureTime.isEmpty ? '—' : trip.departureTime,
                ),
                _infoRow(
                  textTheme,
                  Icons.flag_outlined,
                  'Llegada',
                  trip.arrivalTime.isEmpty ? '—' : trip.arrivalTime,
                ),
                _infoRow(
                  textTheme,
                  Icons.timer_outlined,
                  'Duración',
                  trip.durationLabel,
                ),
                _infoRow(
                  textTheme,
                  Icons.directions_bus_outlined,
                  'Ómnibus',
                  trip.busType.isEmpty ? '—' : trip.busType,
                ),
                _infoRow(
                  textTheme,
                  Icons.place_outlined,
                  'Terminal',
                  trip.terminal.isEmpty ? '—' : trip.terminal,
                ),
                _infoRow(
                  textTheme,
                  Icons.event_seat_outlined,
                  'Asientos',
                  '${trip.seatsAvailable}',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // ── Tarjeta de pasajeros ────────────────────────────────────
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Pasajeros',
                  style: textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: <Widget>[
                    IconButton(
                      color: AppColors.link,
                      onPressed: provider.passengerCount > 1
                          ? () => provider
                              .setPassengerCount(provider.passengerCount - 1)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      '${provider.passengerCount}',
                      style: textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      color: AppColors.link,
                      onPressed: provider.passengerCount < 6
                          ? () => provider
                              .setPassengerCount(provider.passengerCount + 1)
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                    const Spacer(),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            'Precio por pasajero',
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.onSurfaceSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          PriceTag(
                            amount: trip.totalPrice,
                            currency: trip.currency,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Text(
              'El importe final se confirma al pagar.',
              style: textTheme.labelMedium
                  ?.copyWith(color: AppColors.onSurfaceSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
