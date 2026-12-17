import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../data/models/reservation_model.dart';

/// Sección "Tu próximo viaje": título + card con la reserva más cercana.
///
/// Recibe solo la reserva y un callback para "Ver detalle" — no conoce
/// providers ni navegación.
class NextTripCard extends StatelessWidget {
  const NextTripCard({
    super.key,
    required this.reservation,
    required this.onViewDetail,
  });

  final ReservationModel reservation;
  final ValueChanged<String> onViewDetail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final departure = reservation.departureDateTime ?? reservation.departure;
    final statusColor = _statusColor(reservation.status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tu próximo viaje',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1A2A4F), Color(0xFF141E33)],
            ),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.outline),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.directions_bus, color: AppColors.link),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: Text(
                            reservation.statusLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          reservation.routeLabel,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Salida: ${departure != null ? '${DateFormatter.relative(departure)} · ${DateFormatter.shortDate(departure)}' : '—'}'
                          ' ${reservation.departureTime}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => onViewDetail(reservation.id),
                child: const Text('Ver detalle'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _statusColor(ReservationStatus status) {
    switch (status) {
      case ReservationStatus.confirmed:
        return AppColors.success;
      case ReservationStatus.pending:
        return AppColors.warning;
      case ReservationStatus.cancelled:
      case ReservationStatus.rejected:
        return AppColors.danger;
      case ReservationStatus.unknown:
        return AppColors.onSurfaceSecondary;
    }
  }
}
