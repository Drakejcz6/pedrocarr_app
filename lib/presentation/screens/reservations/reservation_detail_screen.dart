import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_shimmer.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/price_tag.dart';
import '../../../data/models/passenger_model.dart';
import '../../../data/models/reservation_model.dart';
import '../../../routes/app_routes.dart';
import '../../providers/reservation_provider.dart';

/// Detalle del viaje: pasaje con código QR, datos de salida, pasajeros,
/// seguimiento GPS del bus y acciones de pago/cancelación.
class ReservationDetailScreen extends StatefulWidget {
  const ReservationDetailScreen({super.key, required this.reservationId});

  final String reservationId;

  @override
  State<ReservationDetailScreen> createState() =>
      _ReservationDetailScreenState();
}

class _ReservationDetailScreenState extends State<ReservationDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ReservationProvider>().openReservation(widget.reservationId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReservationProvider>();
    final theme = Theme.of(context);
    final reservation = provider.selectedReservation;

    Widget body;
    if (provider.isLoadingReservations && reservation == null) {
      body = Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: LoadingShimmer.list(count: 3, height: 90),
      );
    } else if (reservation == null) {
      body = ErrorView(
        message: provider.reservationsError.isNotEmpty
            ? provider.reservationsError
            : 'No se pudo cargar la reserva.',
        onRetry: () {
          context
              .read<ReservationProvider>()
              .openReservation(widget.reservationId);
        },
      );
    } else {
      body = RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => context
            .read<ReservationProvider>()
            .openReservation(widget.reservationId),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTicketCard(reservation, theme),
              const SizedBox(height: AppSpacing.md),
              if (reservation.code.isNotEmpty) ...[
                _buildQrCard(reservation, theme),
                const SizedBox(height: AppSpacing.md),
              ],
              _buildTripDataCard(reservation, theme),
              const SizedBox(height: AppSpacing.md),
              if (reservation.passengers.isNotEmpty) ...[
                _buildPassengersCard(reservation, theme),
                const SizedBox(height: AppSpacing.md),
              ],
              _buildTrackingCard(reservation, theme),
              const SizedBox(height: AppSpacing.md),
              _buildReminderCard(theme),
              const SizedBox(height: AppSpacing.xl),
              _buildActions(provider, reservation, theme),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del viaje')),
      body: body,
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      );

  // ── 1. Tarjeta del pasaje ────────────────────────────────────────────

  Widget _buildTicketCard(ReservationModel reservation, ThemeData theme) {
    final statusColor = _statusColor(reservation.status);
    final departureText = StringBuffer(
      'Salida: ${DateFormatter.fullDate(reservation.departure ?? DateTime.now())}',
    );
    if (reservation.departureTime.isNotEmpty) {
      departureText.write(' · ${reservation.departureTime}');
    }

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B2B50), AppColors.surfaceContainer],
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.outline),
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      departureText.toString(),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (reservation.code.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.md),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'CÓDIGO',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      reservation.code,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              PriceTag(
                amount: reservation.totalAmount,
                currency: reservation.currency,
                large: true,
              ),
              const Spacer(),
              Text(
                '${reservation.passengersCount} pasajero(s)',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── 2. QR del pasaje ────────────────────────────────────────────────

  Widget _buildQrCard(ReservationModel reservation, ThemeData theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: QrImageView(
              data: 'PEDROCARR|${reservation.code}',
              version: QrVersions.auto,
              size: 170,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: Color(0xFF141E33),
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Color(0xFF141E33),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Muestra este código al subir al bus',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }

  // ── 3. Datos del viaje ───────────────────────────────────────────────

  Widget _buildTripDataCard(ReservationModel reservation, ThemeData theme) {
    return Container(
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Datos del viaje',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildInfoRow(
            Icons.radio_button_checked,
            'Terminal / punto de partida',
            reservation.terminal.isNotEmpty
                ? reservation.terminal
                : reservation.originName,
            theme,
          ),
          _buildInfoRow(
            Icons.place_outlined,
            'Destino',
            reservation.destinationName,
            theme,
          ),
          _buildInfoRow(
            Icons.calendar_today_outlined,
            'Fecha',
            DateFormatter.fullDate(reservation.departure ?? DateTime.now()),
            theme,
          ),
          _buildInfoRow(
            Icons.schedule,
            'Hora de salida',
            reservation.departureTime.isEmpty ? '—' : reservation.departureTime,
            theme,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String label,
    String value,
    ThemeData theme,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.link),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 4. Pasajeros ──────────────────────────────────────────────────────

  Widget _buildPassengersCard(ReservationModel reservation, ThemeData theme) {
    return Container(
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pasajeros',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < reservation.passengers.length; i++) ...[
            if (i > 0) const Divider(height: AppSpacing.xl),
            _buildPassengerRow(reservation.passengers[i], theme),
          ],
        ],
      ),
    );
  }

  Widget _buildPassengerRow(PassengerModel passenger, ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${passenger.firstName} ${passenger.lastName}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'CI: ${passenger.documentNumber}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppColors.surfaceInput,
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: AppColors.outline),
          ),
          child: Text(
            passenger.genre.label,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.onSurfaceTertiary),
          ),
        ),
      ],
    );
  }

  // ── 5. Seguimiento del bus ─────────────────────────────────────────

  Widget _buildTrackingCard(ReservationModel reservation, ThemeData theme) {
    return Container(
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_outlined, color: AppColors.link),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Seguimiento del bus',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Sigue tu bus combinando el trayecto (origen, paradas y destino) '
            'con tu GPS en vivo: verás dónde estás, la distancia a la '
            'terminal y la posición estimada del bus en la ruta.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Ver seguimiento en tiempo real',
            icon: Icons.radar,
            height: 44,
            onPressed: () => Navigator.pushNamed(
              context,
              Routes.tracking,
              arguments: reservation,
            ),
          ),
        ],
      ),
    );
  }

  // ── 6. Recordatorio ──────────────────────────────────────────────────

  Widget _buildReminderCard(ThemeData theme) {
    return Container(
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.alarm_outlined, color: AppColors.warning),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recordatorio automático',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  'Te avisaremos 1 día antes de la fecha de tu viaje.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 7. Acciones ───────────────────────────────────────────────────────

  Widget _buildActions(
    ReservationProvider provider,
    ReservationModel reservation,
    ThemeData theme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reservation.canPay) ...[
          PrimaryButton(
            label: 'Pagar ahora',
            icon: Icons.credit_card,
            onPressed: () => Navigator.pushNamed(
              context,
              Routes.payment,
              arguments: reservation,
            ),
          ),
          if (!provider.isOnline) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Necesitas conexión para pagar.',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium
                  ?.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
        ],
        if (reservation.canCancel)
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
            ),
            onPressed: () => _confirmCancelReservation(reservation),
            child: const Text('Cancelar reserva'),
          ),
      ],
    );
  }

  // ── Cancelación ──────────────────────────────────────────────────────

  Future<void> _confirmCancelReservation(ReservationModel reservation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceContainer,
        title: const Text('¿Cancelar esta reserva?'),
        content: const Text(
          'La reserva quedará cancelada y recibirás su notificación.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancelar reserva'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final provider = context.read<ReservationProvider>();
    final ok = await provider.cancelReservation(reservation.id);
    if (!mounted) return;
    final message = ok
        ? 'Reserva cancelada.'
        : (provider.reservationsError.isNotEmpty
            ? provider.reservationsError
            : 'No se pudo cancelar.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    if (ok) {
      Navigator.pop(context);
    }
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
