import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../data/models/passenger_model.dart';
import '../../../data/models/reservation_model.dart';
import '../../../routes/app_routes.dart';

/// Confirmación de pago / voucher de reserva — paridad con `code.html`.
///
/// Modal sheet (rounded top) sobre backdrop con dot grid:
///   - Grab handle + logo PEDROCARR + botón cerrar
///   - Hero con icono + título + subtítulo (3 estados)
///   - Amount strip con badge de estado
///   - Voucher card estilo boarding-pass con perforación inferior
///     (código reserva, ruta, chip de viaje, fecha/hora, pasajeros,
///     equipaje, importe total)
///   - 3 acciones: primaria (Descargar / Pagar), secundaria
///     (Ver en Mis reservas / Descargar), link (Volver al inicio)
///
/// **Estado** derivado de [ReservationModel.status]:
///   - `confirmed` → `payed` (check verde + "¡Felicidades!")
///   - `pending`   → `pending` (reloj + "Reserva creada")
///   - `rejected`/`cancelled` → `failed` (banner de error)
class VoucherScreen extends StatelessWidget {
  const VoucherScreen({super.key, required this.reservation});

  final ReservationModel reservation;

  @override
  Widget build(BuildContext context) {
    final status = _resolveStatus(reservation);

    return Scaffold(
      backgroundColor: AppColors.surfaceHeader,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _NavyDotGridPainter()),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: _buildSheet(context, status),
            ),
          ],
        ),
      ),
    );
  }

  _VoucherStatus _resolveStatus(ReservationModel r) {
    switch (r.status) {
      case ReservationStatus.confirmed:
        return _VoucherStatus.payed;
      case ReservationStatus.pending:
        return _VoucherStatus.pending;
      case ReservationStatus.rejected:
      case ReservationStatus.cancelled:
        return _VoucherStatus.failed;
      case ReservationStatus.unknown:
        return _VoucherStatus.pending;
    }
  }

  Widget _buildSheet(BuildContext context, _VoucherStatus status) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.outline),
          left: BorderSide(color: AppColors.outline),
          right: BorderSide(color: AppColors.outline),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.65),
            blurRadius: 32,
            offset: const Offset(0, -12),
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outline,
                  borderRadius: BorderRadius.circular(9999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildTopRow(context),
            const SizedBox(height: 12),
            _buildHero(status),
            const SizedBox(height: 12),
            if (status == _VoucherStatus.failed) ...[
              _buildFailedBanner(),
              const SizedBox(height: 12),
            ],
            _buildAmountStrip(status),
            const SizedBox(height: 12),
            _buildVoucherCard(context),
            const SizedBox(height: 12),
            _buildActions(context, status),
          ],
        ),
      ),
    );
  }

  // ── Top row ─────────────────────────────────────────────────────────

  Widget _buildTopRow(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 40, height: 40),
        const Spacer(),
        _buildLogo(),
        const Spacer(),
        _buildCircleButton(
          icon: Icons.close,
          tooltip: 'Cerrar confirmación',
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }

  Widget _buildLogo() {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outline.withOpacity(0.8)),
      ),
      alignment: Alignment.center,
      child: const Text(
        'P',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surfaceInput,
        shape: CircleBorder(side: BorderSide(color: AppColors.outline)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 18, color: AppColors.onSurface),
          ),
        ),
      ),
    );
  }

  // ── Hero ────────────────────────────────────────────────────────────

  Widget _buildHero(_VoucherStatus status) {
    final config = _heroConfig(status);
    return Column(
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: config.iconBg,
            shape: BoxShape.circle,
            boxShadow: config.iconShadow != null
                ? [
                    BoxShadow(
                      color: config.iconShadow!,
                      blurRadius: 28,
                    ),
                  ]
                : null,
          ),
          child: Icon(config.icon, size: 42, color: config.iconColor),
        ),
        const SizedBox(height: 12),
        Text(
          config.title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 28 / 22,
            color: AppColors.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: Text(
            config.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              height: 15 / 11,
              color: AppColors.onSurfaceTertiary,
            ),
          ),
        ),
      ],
    );
  }

  _HeroConfig _heroConfig(_VoucherStatus status) {
    switch (status) {
      case _VoucherStatus.payed:
        return const _HeroConfig(
          icon: Icons.check,
          iconBg: Color(0xFF22C55E),
          iconColor: Colors.white,
          iconShadow: Color(0x5A22A45D),
          title: '¡Felicidades!',
          subtitle: 'Pago confirmado · Transfermóvil',
        );
      case _VoucherStatus.pending:
        return const _HeroConfig(
          icon: Icons.schedule,
          iconBg: AppColors.surfaceInput,
          iconColor: AppColors.link,
          title: 'Reserva creada',
          subtitle:
              'Las reservaciones pendientes de pago no tienen disponibilidad '
              'garantizada. Para asegurar su reservación es imprescindible '
              'completar el pago.',
        );
      case _VoucherStatus.failed:
        return const _HeroConfig(
          icon: Icons.schedule,
          iconBg: AppColors.surfaceInput,
          iconColor: AppColors.link,
          title: 'Reserva creada',
          subtitle:
              'Las reservaciones pendientes de pago no tienen disponibilidad '
              'garantizada. Para asegurar su reservación es imprescindible '
              'completar el pago.',
        );
    }
  }

  Widget _buildFailedBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF43F5E).withOpacity(0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFB7185).withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.error, size: 20, color: Color(0xFFFCA5A5)),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Error en el pago — Se detectó un error durante el pago. '
              'Inténtelo nuevamente dentro de 30 minutos.',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                height: 15 / 11,
                color: Color(0xFFFECDD3),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Amount strip ────────────────────────────────────────────────────

  Widget _buildAmountStrip(_VoucherStatus status) {
    final config = _amountConfig(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          Icon(config.icon, size: 18, color: config.iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  config.label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    height: 14 / 10,
                    color: AppColors.onSurfaceSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: config.badgeBg,
                    borderRadius: BorderRadius.circular(9999),
                    border: Border.all(color: config.badgeBorder),
                  ),
                  child: Text(
                    config.badgeLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      height: 14 / 10,
                      color: config.badgeText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text(
            _formatAmount(reservation.totalAmount, reservation.currency),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 28 / 22,
              color: AppColors.onSurface,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  _AmountConfig _amountConfig(_VoucherStatus status) {
    switch (status) {
      case _VoucherStatus.payed:
        return _AmountConfig(
          icon: Icons.check_circle,
          iconColor: const Color(0xFF6EE7B7),
          label: 'Importe pagado',
          badgeLabel: 'Pagadas',
          badgeBg: const Color(0xFF22C55E).withOpacity(0.15),
          badgeBorder: const Color(0xFF34D399).withOpacity(0.4),
          badgeText: const Color(0xFF6EE7B7),
        );
      case _VoucherStatus.pending:
      case _VoucherStatus.failed:
        return _AmountConfig(
          icon: Icons.schedule,
          iconColor: const Color(0xFFFCD34D),
          label: 'Importe a pagar',
          badgeLabel: 'Por pagar',
          badgeBg: const Color(0xFFF59E0B).withOpacity(0.15),
          badgeBorder: const Color(0xFFFBBF24).withOpacity(0.4),
          badgeText: const Color(0xFFFCD34D),
        );
    }
  }

  // ── Voucher card ────────────────────────────────────────────────────

  Widget _buildVoucherCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 24,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _PerforationPainter(
          color: AppColors.surfaceContainer,
          gap: 20,
          radius: 6,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      reservation.code.isEmpty ? '—' : reservation.code,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        height: 22 / 16,
                        color: AppColors.link,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  _buildCircleButton(
                    icon: Icons.download,
                    tooltip: 'Descargar voucher',
                    onTap: () => _showToast(context, 'Descarga próximamente'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildRouteBlock(),
              const SizedBox(height: 12),
              _buildDashedDivider(),
              const SizedBox(height: 12),
              _buildPassengersSection(),
              const SizedBox(height: 12),
              _buildBaggageSection(),
              const SizedBox(height: 12),
              _buildDashedDivider(),
              const SizedBox(height: 12),
              _buildTotalRow(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRouteBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                reservation.originName.toUpperCase(),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 24 / 18,
                  color: AppColors.onSurface,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 16,
                    height: 1,
                    color: AppColors.onSurfaceSecondary,
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.directions_bus,
                    size: 16,
                    color: AppColors.link,
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 16,
                    height: 1,
                    color: AppColors.onSurfaceSecondary,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Text(
                reservation.destinationName.toUpperCase(),
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 24 / 18,
                  color: AppColors.onSurface,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // Chip del viaje: ReservationModel no expone tripNumber; se
            // usa `id` como referencia. Si el backend lo incluye en el
            // futuro, leer desde `reservation.passengers.first` o
            // extender el modelo.
            if (reservation.id.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Text(
                  reservation.id,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    height: 14 / 10,
                    color: AppColors.link,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            const Text('·',
                style: TextStyle(color: AppColors.onSurfaceSecondary)),
            Text(
              DateFormatter.fullDate(
                reservation.departure ?? DateTime.now(),
              ),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                height: 15 / 11,
                color: AppColors.onSurfaceTertiary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            if (reservation.departureTime.isNotEmpty) ...[
              const Text('·',
                  style: TextStyle(color: AppColors.onSurfaceSecondary)),
              Text(
                reservation.departureTime,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  height: 15 / 11,
                  color: AppColors.onSurfaceTertiary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildDashedDivider() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 8).floor();
        return Row(
          children: List.generate(
            count,
            (_) => Expanded(
              child: Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                color: AppColors.outline,
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Pasajeros ───────────────────────────────────────────────────────

  Widget _buildPassengersSection() {
    if (reservation.passengers.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PASAJEROS',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            height: 14 / 10,
            color: AppColors.onSurfaceSecondary,
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < reservation.passengers.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _buildPassengerRow(reservation.passengers[i]),
        ],
      ],
    );
  }

  Widget _buildPassengerRow(PassengerModel passenger) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.outline),
          ),
          alignment: Alignment.center,
          child: Text(
            _initials(passenger),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 18 / 13,
              color: AppColors.link,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      '${passenger.firstName} ${passenger.lastName}'.trim(),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 20 / 14,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(9999),
                      border: Border.all(color: AppColors.outline),
                    ),
                    child: Text(
                      _ageType(passenger),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        height: 14 / 10,
                        color: AppColors.onSurfaceTertiary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'NÚMERO DE ID · ${passenger.documentNumber}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  height: 15 / 11,
                  color: AppColors.onSurfaceSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _initials(PassengerModel p) {
    final f = p.firstName.trim();
    final l = p.lastName.trim();
    final fi = f.isEmpty ? '' : f[0].toUpperCase();
    final li = l.isEmpty ? '' : l[0].toUpperCase();
    final out = '$fi$li';
    return out.isEmpty ? '?' : out;
  }

  /// Adulto / Niño / Bebé según `birthDay` (si falta, Adulto).
  String _ageType(PassengerModel p) {
    final bd = p.birthDay;
    if (bd == null) return 'Adulto';
    final age = DateTime.now().difference(bd).inDays ~/ 365;
    if (age < 2) return 'Bebé';
    if (age < 12) return 'Niño';
    return 'Adulto';
  }

  // ── Equipaje y total ────────────────────────────────────────────────

  Widget _buildBaggageSection() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer.withOpacity(0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: const [
          Icon(Icons.luggage, size: 18, color: AppColors.link),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'EQUIPAJE — 1 × 23 kg incluida por pasajero',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                height: 15 / 11,
                color: AppColors.onSurfaceTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        const Text(
          'IMPORTE TOTAL',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            height: 14 / 10,
            color: AppColors.onSurfaceSecondary,
          ),
        ),
        Text(
          _formatAmount(reservation.totalAmount, reservation.currency),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 22 / 16,
            color: AppColors.onSurface,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  // ── Actions ─────────────────────────────────────────────────────────

  Widget _buildActions(BuildContext context, _VoucherStatus status) {
    final config = _actionConfig(status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: () => _handlePrimary(context, status),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onSurface,
              elevation: 4,
              shadowColor: AppColors.primary.withOpacity(0.28),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(config.primaryIcon, size: 18),
                const SizedBox(width: 8),
                Text(
                  config.primaryLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 18 / 13,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: () => _handleSecondary(context, status),
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.surfaceInput,
              foregroundColor: AppColors.onSurface,
              side: const BorderSide(color: AppColors.outline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              config.secondaryLabel,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 18 / 13,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: TextButton(
            onPressed: () => Navigator.of(context)
                .pushNamedAndRemoveUntil(Routes.home, (r) => false),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onSurfaceSecondary,
            ),
            child: const Text(
              'Volver al inicio',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 16 / 12,
              ),
            ),
          ),
        ),
      ],
    );
  }

  _ActionConfig _actionConfig(_VoucherStatus status) {
    switch (status) {
      case _VoucherStatus.payed:
        return const _ActionConfig(
          primaryIcon: Icons.download,
          primaryLabel: 'Descargar voucher',
          secondaryLabel: 'Ver en Mis reservas',
        );
      case _VoucherStatus.pending:
      case _VoucherStatus.failed:
        return _ActionConfig(
          primaryIcon: Icons.lock,
          primaryLabel:
              'Pagar ${_formatAmount(reservation.totalAmount, reservation.currency)}',
          secondaryLabel: 'Descargar voucher',
        );
    }
  }

  void _handlePrimary(BuildContext context, _VoucherStatus status) {
    if (status == _VoucherStatus.payed) {
      _showToast(context, 'Descarga próximamente');
    } else {
      // Pendiente o fallido → ir a pagar.
      Navigator.of(context).pushReplacementNamed(
        Routes.payment,
        arguments: reservation,
      );
    }
  }

  void _handleSecondary(BuildContext context, _VoucherStatus status) {
    if (status == _VoucherStatus.payed) {
      // Ver en Mis reservas → detail.
      Navigator.of(context).pushReplacementNamed(
        Routes.reservationDetail,
        arguments: reservation.id,
      );
    } else {
      _showToast(context, 'Descarga próximamente');
    }
  }

  void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
  }

  /// Formato `24 000 CUP` (miles con espacio, como el HTML).
  String _formatAmount(double amount, String currency) {
    final intPart = amount.truncate();
    final formatted = intPart.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]} ',
        );
    return '$formatted $currency';
  }
}

// ── Enums / Configs ──────────────────────────────────────────────────

enum _VoucherStatus { payed, pending, failed }

class _HeroConfig {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Color? iconShadow;
  final String title;
  final String subtitle;
  const _HeroConfig({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    this.iconShadow,
    required this.title,
    required this.subtitle,
  });
}

class _AmountConfig {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String badgeLabel;
  final Color badgeBg;
  final Color badgeBorder;
  final Color badgeText;
  const _AmountConfig({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.badgeLabel,
    required this.badgeBg,
    required this.badgeBorder,
    required this.badgeText,
  });
}

class _ActionConfig {
  final IconData primaryIcon;
  final String primaryLabel;
  final String secondaryLabel;
  const _ActionConfig({
    required this.primaryIcon,
    required this.primaryLabel,
    required this.secondaryLabel,
  });
}

// ── Painters ─────────────────────────────────────────────────────────

class _NavyDotGridPainter extends CustomPainter {
  const _NavyDotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.06)
      ..style = PaintingStyle.fill;
    const spacing = 16.0;
    const radius = 1.0;
    for (double x = 0; x <= size.width; x += spacing) {
      for (double y = 0; y <= size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Perforación inferior del voucher (semicírculos del color del sheet
/// recortados en el borde de abajo, como `ticket-perforation` del HTML).
class _PerforationPainter extends CustomPainter {
  final Color color;
  final double gap;
  final double radius;

  const _PerforationPainter({
    required this.color,
    required this.gap,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final y = size.height;
    for (double x = gap / 2; x < size.width; x += gap) {
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PerforationPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.gap != gap ||
      oldDelegate.radius != radius;
}
