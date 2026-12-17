import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_shimmer.dart';
import '../../../core/widgets/price_tag.dart';
import '../../../core/widgets/pedrocarr_wordmark.dart';
import '../../../data/models/reservation_model.dart';
import '../../../data/repositories/reservation_repository.dart';
import '../../../routes/app_routes.dart';
import '../../providers/reservation_provider.dart';

// ─────────────────────────────────────────────────────────────────────
//  Modelo local de filtro (mapea los 4 estados del HTML)
// ─────────────────────────────────────────────────────────────────────
enum _ResFilter { all, payed, confirmed, processingPayment, consumed }

const double _kHeaderHeightDefault = 200;
const double _kHeaderOverlap = 24;

// ═════════════════════════════════════════════════════════════════════
//  Pantalla principal
// ═════════════════════════════════════════════════════════════════════
class MyReservationsScreen extends StatefulWidget {
  const MyReservationsScreen({super.key, this.onGoToTab});

  /// Cambia la pestaña activa del shell:
  /// 0 = Inicio, 1 = Buscar, 2 = Mis viajes, 3 = Perfil.
  final void Function(int tabIndex)? onGoToTab;

  @override
  State<MyReservationsScreen> createState() => _MyReservationsScreenState();
}

class _MyReservationsScreenState extends State<MyReservationsScreen> {
  final GlobalKey _headerKey = GlobalKey();
  double _headerHeight = _kHeaderHeightDefault;
  _ResFilter _filter = _ResFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureHeader();
      if (!mounted) return;
      context.read<ReservationProvider>().refreshReservations();
    });
  }

  void _measureHeader() {
    final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && mounted) {
      final h = box.size.height;
      if ((h - _headerHeight).abs() > 0.5) {
        setState(() => _headerHeight = h);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReservationProvider>();
    final all = provider.reservations;
    final filtered = _filtered(all);
    final counts = _counts(all);

    return Scaffold(
      backgroundColor: AppColors.surfaceHeader,
      body: Stack(
        children: [
          // Header (navy + dot-grid + wordmark + tabs)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _buildHeader(provider, counts, key: _headerKey),
          ),
          // Sheet (solapa 24 px el header)
          Positioned(
            top: _headerHeight - _kHeaderOverlap,
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildSheet(provider, filtered),
          ),
        ],
      ),
    );
  }

  // ── Header ──────────────────────────────────────────────────────────
  Widget _buildHeader(
    ReservationProvider provider,
    Map<_ResFilter, int> counts, {
    Key? key,
  }) {
    return Container(
      key: key,
      decoration: const BoxDecoration(
        color: AppColors.surfaceHeader,
      ),
      child: CustomPaint(
        painter: _DotGridPainter(),
        child: Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            top: AppSpacing.md,
            bottom: 48,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar
              Row(
                children: [
                  _headerCircleButton(
                    icon: Icons.arrow_back,
                    tooltip: 'Volver al inicio',
                    onTap: () => widget.onGoToTab?.call(0),
                  ),
                  Expanded(
                    child: Center(
                      child: PedrocarrMark(
                        size: 40,
                        borderColor: AppColors.outline.withOpacity(0.8),
                      ),
                    ),
                  ),
                  _headerCircleButton(
                    icon: Icons.add,
                    tooltip: 'Buscar nuevo viaje',
                    onTap: () => widget.onGoToTab?.call(1),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              // Título
              Text(
                'Mis reservas',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 22 / 16,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              // Tabs con sliding pill
              _FilterTabs(
                labels: [
                  'Todas (${counts[_ResFilter.all] ?? 0})',
                  'Pagadas',
                  'Por pagar',
                  'Procesando pago',
                  'Consumidas',
                ],
                selectedIndex: _indexOf(_filter),
                onChanged: (i) =>
                    setState(() => _filter = _ResFilter.values[i]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerCircleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surfaceInput,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: AppColors.outline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: AppColors.onSurface, size: 20),
          ),
        ),
      ),
    );
  }

  // ── Sheet ───────────────────────────────────────────────────────────
  Widget _buildSheet(
    ReservationProvider provider,
    List<ReservationModel> list,
  ) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      child: Column(
        children: [
          if (provider.isOfflineData && provider.reservations.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: _offlineBadge(theme),
            ),
          Expanded(
            child: _buildBody(provider, list, theme),
          ),
        ],
      ),
    );
  }

  Widget _offlineBadge(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: const Color(0x1FF59E0B),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        'Datos guardados',
        style: theme.textTheme.labelSmall?.copyWith(
          color: AppColors.warning,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildBody(
    ReservationProvider provider,
    List<ReservationModel> list,
    ThemeData theme,
  ) {
    if (provider.authRequired) {
      return EmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Inicia sesión',
        message: 'Inicia sesión para ver tus reservas y descargar tus pasajes.',
        actionLabel: 'Iniciar sesión',
        onAction: _goToLogin,
      );
    }
    if (provider.isLoadingReservations && list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: LoadingShimmer.list(count: 4, height: 180),
      );
    }
    if (provider.reservationsError.isNotEmpty && list.isEmpty) {
      return ErrorView(
        message: provider.reservationsError,
        onRetry: () =>
            context.read<ReservationProvider>().refreshReservations(),
      );
    }
    if (list.isEmpty) {
      return EmptyState(
        icon: Icons.luggage_outlined,
        title: _emptyTitle(),
        message: _emptyMessage(),
        actionLabel:
            _filter == _ResFilter.all || _filter == _ResFilter.confirmed
                ? 'Buscar pasajes'
                : null,
        onAction: _filter == _ResFilter.all || _filter == _ResFilter.confirmed
            ? () => widget.onGoToTab?.call(1)
            : null,
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () =>
          context.read<ReservationProvider>().refreshReservations(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          for (int i = 0; i < list.length; i++) ...[
            _buildCard(list[i], theme),
            if (i < list.length - 1) const SizedBox(height: AppSpacing.md),
          ],
          if (provider.lastUpdate != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: Text(
                'Actualizado: ${DateFormatter.dateTime(provider.lastUpdate!)}',
                style: theme.textTheme.labelSmall,
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  // ── Tarjeta tipo ticket ─────────────────────────────────────────────
  Widget _buildCard(ReservationModel r, ThemeData theme) {
    final f = _resolveFilter(r);
    final style = _styleFor(f);
    final isConsumed = f == _ResFilter.consumed;

    final route = _routeParts(r);
    final depTime = _formatTime(_safe(r, 'departureTime'));
    final arrTime = _formatTime(_safe(r, 'arrivalTime'));
    final busLabel = _busLabel(r);

    return Container(
      decoration: BoxDecoration(
        gradient: isConsumed
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.surfaceInput,
                  AppColors.surfaceContainer.withOpacity(0.95),
                ],
              ),
        color: isConsumed ? AppColors.surfaceInput.withOpacity(0.6) : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.outline.withOpacity(isConsumed ? 0.7 : 0.9),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isConsumed ? 0.24 : 0.40),
            blurRadius: isConsumed ? 20 : 28,
            offset: Offset(0, isConsumed ? 8 : 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barra superior de color
          Container(
            height: 4,
            decoration: BoxDecoration(
              gradient: isConsumed
                  ? null
                  : LinearGradient(
                      colors: [
                        style.color,
                        style.color.withOpacity(0.5),
                        Colors.transparent
                      ],
                    ),
              color: isConsumed ? AppColors.outline.withOpacity(0.5) : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ID + bus | pill
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            r.id,
                            style: TextStyle(
                              color: isConsumed
                                  ? AppColors.onSurfaceTertiary
                                  : AppColors.link,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                              letterSpacing: 0.2,
                            ),
                          ),
                          if (busLabel.isNotEmpty) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.surfaceContainer.withOpacity(0.8),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: AppColors.outline.withOpacity(0.7),
                                ),
                              ),
                              child: Text(
                                busLabel,
                                style: TextStyle(
                                  color: AppColors.onSurfaceSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    _statusPill(f, style, isConsumed),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                // Ruta
                _routeRow(route.origin, depTime, route.destination, arrTime,
                    isConsumed),
                const SizedBox(height: AppSpacing.md),
                // Caja meta
                _metaBox(r, isConsumed),
              ],
            ),
          ),
          // Divisoria perforada
          _perforatedDivider(),
          // Acciones
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: _actions(r, f),
          ),
        ],
      ),
    );
  }

  Widget _statusPill(_ResFilter f, _StatusStyle s, bool isConsumed) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: s.bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: s.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: s.color,
              shape: BoxShape.circle,
              boxShadow: isConsumed
                  ? null
                  : [BoxShadow(color: s.color.withOpacity(0.8), blurRadius: 6)],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            s.label,
            style: TextStyle(
              color: s.color,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _routeRow(
    String origin,
    String depTime,
    String destination,
    String arrTime,
    bool isConsumed,
  ) {
    final labelColor =
        isConsumed ? AppColors.onSurfaceTertiary : AppColors.onSurface;
    final cityColor =
        isConsumed ? AppColors.onSurfaceSecondary : AppColors.onSurfaceTertiary;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                depTime,
                style: TextStyle(
                  color: labelColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 24 / 18,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                origin.toUpperCase(),
                style: TextStyle(
                  color: cityColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  height: 15 / 11,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        // Middle: dot — dash — bus — dash — dot
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dot(AppColors.link.withOpacity(0.7), isConsumed),
              const SizedBox(width: 6),
              _DashedLine(
                width: 16,
                color: AppColors.outline,
              ),
              const SizedBox(width: 6),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.outline.withOpacity(0.8),
                  ),
                ),
                child: Icon(
                  Icons.directions_bus,
                  size: 15,
                  color: isConsumed
                      ? AppColors.onSurfaceSecondary
                      : AppColors.link,
                ),
              ),
              const SizedBox(width: 6),
              _DashedLine(width: 16, color: AppColors.outline),
              const SizedBox(width: 6),
              _dot(AppColors.primary, isConsumed),
            ],
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                arrTime,
                style: TextStyle(
                  color: labelColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 24 / 18,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                destination.toUpperCase(),
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: cityColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  height: 15 / 11,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dot(Color color, bool isConsumed) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        color: isConsumed ? AppColors.outline : color,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _metaBox(ReservationModel r, bool isConsumed) {
    final depDate = r.departure ?? DateTime.now();
    final dateText = _formatSpanishDate(depDate);
    final paxText = _paxSummary(r);
    final meta = paxText.isEmpty ? dateText : '$dateText · $paxText';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer.withOpacity(isConsumed ? 0.4 : 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.outline.withOpacity(isConsumed ? 0.5 : 0.6),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 15,
                  color: AppColors.onSurfaceSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    meta,
                    style: TextStyle(
                      color: AppColors.onSurfaceSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      height: 15 / 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          PriceTag(
            amount: r.totalAmount,
            currency: r.currency,
          ),
        ],
      ),
    );
  }

  // ── Divisoria perforada ─────────────────────────────────────────────
  Widget _perforatedDivider() {
    return SizedBox(
      height: 16,
      child: Row(
        children: [
          _notch(isLeft: true),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _DashedLine(
                width: double.infinity,
                color: AppColors.outline.withOpacity(0.8),
              ),
            ),
          ),
          _notch(isLeft: false),
        ],
      ),
    );
  }

  Widget _notch({required bool isLeft}) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        shape: BoxShape.circle,
        border: Border(
          right: isLeft
              ? BorderSide(color: AppColors.outline.withOpacity(0.9))
              : BorderSide.none,
          left: isLeft
              ? BorderSide.none
              : BorderSide(color: AppColors.outline.withOpacity(0.9)),
        ),
      ),
    );
  }

  // ── Acciones por estado ─────────────────────────────────────────────
  Widget _actions(ReservationModel r, _ResFilter f) {
    switch (f) {
      case _ResFilter.payed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _primaryAction(
              icon: Icons.share_location,
              label: 'SEGUIMIENTO EN VIVO',
              onTap: () => Navigator.pushNamed(
                context,
                Routes.reservationDetail,
                arguments: r.id,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            _secondaryAction(
              icon: Icons.download,
              label: 'DESCARGAR VOUCHER',
              onTap: () => _showToast('Descargando Voucher-${r.id}.pdf'),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: _secondaryAction(
                    icon: Icons.edit,
                    label: 'MODIFICAR',
                    onTap: () => _openModifySheet(r),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _dangerAction(
                    icon: Icons.close,
                    label: 'CANCELAR',
                    onTap: () => _openCancelSheet(r, isPaid: true),
                  ),
                ),
              ],
            ),
          ],
        );
      case _ResFilter.confirmed: // "Por pagar"
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _primaryAction(
              icon: Icons.lock,
              label: 'PAGAR AHORA',
              onTap: () => Navigator.pushNamed(
                context,
                Routes.payment,
                arguments: r.id,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: _secondaryAction(
                    icon: Icons.edit,
                    label: 'MODIFICAR',
                    onTap: () => _openModifySheet(r),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _dangerAction(
                    icon: Icons.close,
                    label: 'CANCELAR',
                    onTap: () => _openCancelSheet(r, isPaid: false),
                  ),
                ),
              ],
            ),
          ],
        );
      case _ResFilter.processingPayment:
        return const SizedBox.shrink();
      case _ResFilter.consumed:
        return _secondaryAction(
          icon: Icons.download,
          label: 'DESCARGAR VOUCHER',
          onTap: () => _showToast('Descargando Voucher-${r.id}.pdf'),
        );
      case _ResFilter.all:
        return const SizedBox.shrink();
    }
  }

  Widget _primaryAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: AppColors.onPrimary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.onPrimary,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _secondaryAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surfaceContainer.withOpacity(0.8),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.outline.withOpacity(0.8)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: AppColors.link),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.onSurface,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dangerAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surfaceContainer.withOpacity(0.8),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.outline.withOpacity(0.8)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: const Color(0xFFFDA4AF)),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFFFDA4AF),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Modales ─────────────────────────────────────────────────────────
  Future<void> _openCancelSheet(ReservationModel r,
      {required bool isPaid}) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _CancelSheet(reservation: r, isPaid: isPaid),
    );
    if (confirmed == true && mounted) {
      try {
        await ReservationRepository.instance.cancelReservation(r.id);
        if (!mounted) return;
        _showToast('Solicitud de cancelación registrada');
        context.read<ReservationProvider>().refreshReservations();
      } catch (_) {
        if (!mounted) return;
        _showToast('No se pudo cancelar. Reintenta.');
      }
    }
  }

  Future<void> _openModifySheet(ReservationModel r) async {
    final result = await showModalBottomSheet<_ModifyResult>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ModifySheet(reservation: r),
    );
    if (result != null && mounted) {
      _showToast('Reserva ${r.id} actualizada');
      context.read<ReservationProvider>().refreshReservations();
    }
  }

  // ── Helpers ─────────────────────────────────────────────────────────
  Future<void> _goToLogin() async {
    await Navigator.pushNamed(context, Routes.login);
    if (!mounted) return;
    context.read<ReservationProvider>().refreshReservations();
  }

  void _showToast(String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHeader,
        duration: const Duration(milliseconds: 2600),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
        ),
        content: Row(
          children: [
            const Icon(Icons.info_outline, color: AppColors.link, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: AppColors.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _emptyTitle() {
    switch (_filter) {
      case _ResFilter.payed:
        return 'Sin reservas pagadas';
      case _ResFilter.confirmed:
        return 'Sin reservas por pagar';
      case _ResFilter.processingPayment:
        return 'Sin pagos en proceso';
      case _ResFilter.consumed:
        return 'Sin viajes pasados';
      case _ResFilter.all:
        return 'Sin viajes';
    }
  }

  String _emptyMessage() {
    switch (_filter) {
      case _ResFilter.payed:
        return 'Aquí aparecerán tus reservas confirmadas y pagadas.';
      case _ResFilter.confirmed:
        return 'Tienes reservas pendientes de pago.';
      case _ResFilter.processingPayment:
        return 'No hay pagos pendientes de confirmación.';
      case _ResFilter.consumed:
        return 'Aquí aparecerán tus viajes pasados.';
      case _ResFilter.all:
        return 'Aún no tienes viajes. ¡Reserva tu próximo viaje!';
    }
  }

  List<ReservationModel> _filtered(List<ReservationModel> all) {
    if (_filter == _ResFilter.all) return all;
    return all
        .where((r) => _resolveFilter(r) == _filter)
        .toList(growable: false);
  }

  Map<_ResFilter, int> _counts(List<ReservationModel> all) {
    final m = <_ResFilter, int>{_ResFilter.all: all.length};
    for (final f in _ResFilter.values) {
      if (f == _ResFilter.all) continue;
      m[f] = all.where((r) => _resolveFilter(r) == f).length;
    }
    return m;
  }

  _ResFilter _resolveFilter(ReservationModel r) {
    final label = r.statusLabel.toLowerCase();
    if (label.contains('procesando') || label.contains('processing')) {
      return _ResFilter.processingPayment;
    }
    final dep = r.departure;
    if (dep != null && dep.isBefore(DateTime.now())) {
      return _ResFilter.consumed;
    }
    switch (r.status) {
      case ReservationStatus.confirmed:
        return _ResFilter.payed;
      case ReservationStatus.pending:
        return _ResFilter.confirmed;
      case ReservationStatus.cancelled:
      case ReservationStatus.rejected:
      case ReservationStatus.unknown:
        return _ResFilter.consumed;
    }
  }

  _StatusStyle _styleFor(_ResFilter f) {
    switch (f) {
      case _ResFilter.payed:
        return const _StatusStyle(
          color: Color(0xFF6EE7B7), // emerald-300
          bgColor: Color(0x2610B981), // emerald-500/15
          borderColor: Color(0x6634D399), // emerald-400/40
          label: 'Pagadas',
          barColor: Color(0xFF34D399), // emerald-400
        );
      case _ResFilter.confirmed:
        return const _StatusStyle(
          color: Color(0xFFFCD34D), // amber-300
          bgColor: Color(0x26F59E0B), // amber-500/15
          borderColor: Color(0x66FBBF24), // amber-400/40
          label: 'Por pagar',
          barColor: Color(0xFFFBBF24),
        );
      case _ResFilter.processingPayment:
        return _StatusStyle(
          color: AppColors.link,
          bgColor: AppColors.primary.withOpacity(0.15),
          borderColor: AppColors.primary.withOpacity(0.4),
          label: 'Procesando pago',
          barColor: AppColors.primary,
        );
      case _ResFilter.consumed:
        return const _StatusStyle(
          color: AppColors.onSurfaceSecondary,
          bgColor: AppColors.surfaceContainer,
          borderColor: AppColors.outline,
          label: 'Consumidas',
          barColor: AppColors.outline,
        );
      case _ResFilter.all:
        return const _StatusStyle(
          color: AppColors.onSurfaceSecondary,
          bgColor: AppColors.surfaceContainer,
          borderColor: AppColors.outline,
          label: '',
          barColor: AppColors.outline,
        );
    }
  }

  int _indexOf(_ResFilter f) => _ResFilter.values.indexOf(f);

  // ── Lectura defensiva de campos del modelo ─────────────────────────
  // ⚠️ Ajusta estos accesos si tu ReservationModel expone otros nombres.
  dynamic _safe(ReservationModel r, String field) {
    try {
      return (r as dynamic).toJson()[field];
    } catch (_) {
      return null;
    }
  }

  String _formatTime(dynamic raw) {
    if (raw == null) return '';
    if (raw is String) return raw;
    if (raw is int) {
      final h = (raw ~/ 3600) % 24;
      final m = (raw % 3600) ~/ 60;
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
    }
    return raw.toString();
  }

  ({String origin, String destination}) _routeParts(ReservationModel r) {
    final label = r.routeLabel;
    for (final sep in const ['→', '->', ' - ', '—', '–']) {
      final i = label.indexOf(sep);
      if (i != -1) {
        return (
          origin: label.substring(0, i).trim(),
          destination: label.substring(i + sep.length).trim(),
        );
      }
    }
    return (origin: label, destination: '');
  }

  String _busLabel(ReservationModel r) {
    for (final key in const ['busNumber', 'busId', 'vehicleId', 'bus']) {
      final v = _safe(r, key);
      if (v != null && v.toString().isNotEmpty) return 'Bus $v';
    }
    return '';
  }

  String _paxSummary(ReservationModel r) {
    try {
      final dyn = r as dynamic;
      final pax = dyn.passengers;
      if (pax is List && pax.isNotEmpty) {
        int adults = 0;
        int children = 0;
        for (final p in pax) {
          final pDyn = p as dynamic;
          final type =
              (pDyn.type ?? pDyn.typeAge ?? '').toString().toLowerCase();
          if (type.contains('child') ||
              type.contains('niñ') ||
              type == 'nino') {
            children++;
          } else {
            adults++;
          }
        }
        final parts = <String>[];
        if (adults > 0)
          parts.add('$adults ${adults == 1 ? "Adulto" : "Adultos"}');
        if (children > 0)
          parts.add('$children ${children == 1 ? "Niño" : "Niños"}');
        if (parts.isNotEmpty) return parts.join(', ');
      }
      final count = (dyn.passengerCount ?? 0) as int;
      if (count > 0) return '$count ${count == 1 ? "Pasajero" : "Pasajeros"}';
    } catch (_) {}
    return '';
  }

  String _formatSpanishDate(DateTime d) {
    const days = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'];
    const months = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    return '${days[d.weekday % 7]} ${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

// ═════════════════════════════════════════════════════════════════════
//  Tabs con sliding pill
// ═════════════════════════════════════════════════════════════════════
class _FilterTabs extends StatefulWidget {
  const _FilterTabs({
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  State<_FilterTabs> createState() => _FilterTabsState();
}

class _FilterTabsState extends State<_FilterTabs> {
  late final List<GlobalKey> _keys;
  double _indicatorLeft = 0;
  double _indicatorWidth = 0;
  bool _measured = false;

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.labels.length, (_) => GlobalKey());
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _measure(animate: false));
  }

  @override
  void didUpdateWidget(covariant _FilterTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.labels.length != widget.labels.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    }
  }

  void _measure({bool animate = true}) {
    if (!mounted) return;
    final key = _keys[widget.selectedIndex];
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    final parent = context.findRenderObject() as RenderBox?;
    if (box == null || parent == null) return;
    final offset = box.localToGlobal(Offset.zero, ancestor: parent);
    final left = offset.dx;
    final width = box.size.width;
    if (!_measured ||
        (left - _indicatorLeft).abs() > 0.5 ||
        (width - _indicatorWidth).abs() > 0.5) {
      setState(() {
        _indicatorLeft = left;
        _indicatorWidth = width;
        _measured = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surfaceInput,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.outline.withOpacity(0.8)),
        ),
        child: Stack(
          children: [
            if (_measured)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 280),
                curve: const Cubic(0.22, 1, 0.36, 1),
                left: _indicatorLeft - 4,
                top: 0,
                bottom: 0,
                width: _indicatorWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withOpacity(0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            Row(
              children: [
                for (int i = 0; i < widget.labels.length; i++) ...[
                  _chip(i, widget.labels[i]),
                  if (i < widget.labels.length - 1) const SizedBox(width: 4),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(int i, String label) {
    final selected = i == widget.selectedIndex;
    return InkWell(
      key: _keys[i],
      borderRadius: BorderRadius.circular(999),
      onTap: () => widget.onChanged(i),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color:
                selected ? AppColors.onPrimary : AppColors.onSurfaceSecondary,
            fontSize: 10,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            letterSpacing: 0.6,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════
//  Bottom sheet de cancelación
// ═════════════════════════════════════════════════════════════════════
class _CancelSheet extends StatelessWidget {
  const _CancelSheet({required this.reservation, required this.isPaid});

  final ReservationModel reservation;
  final bool isPaid;

  @override
  Widget build(BuildContext context) {
    final policy = isPaid
        ? 'Al cancelar con 72 h o más de anticipación recibes el 90% de reembolso por el mismo método de pago. Entre 24 y 72 h aplica un reembolso del 60%.'
        : 'Esta reserva está pendiente de pago y se cancelará sin cargos.';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.outline),
          left: BorderSide(color: AppColors.outline),
          right: BorderSide(color: AppColors.outline),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outline,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Cancelar reserva',
                    style: TextStyle(
                      color: AppColors.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _closeButton(context),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              policy,
              style: TextStyle(
                color: AppColors.onSurfaceTertiary,
                fontSize: 11,
                fontWeight: FontWeight.w400,
                height: 15 / 11,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _sheetButton(
                    label: 'Mantener',
                    color: AppColors.onSurface,
                    bgColor: AppColors.surfaceInput,
                    borderColor: AppColors.outline,
                    onTap: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _sheetButton(
                    label: 'Confirmar cancelación',
                    color: const Color(0xFFFECDD3),
                    bgColor: const Color(0x33F43F5E),
                    borderColor: const Color(0x80FB7185),
                    onTap: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _closeButton(BuildContext context) {
    return Material(
      color: AppColors.surfaceInput,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: AppColors.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => Navigator.pop(context, false),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(Icons.close, color: AppColors.onSurface, size: 18),
        ),
      ),
    );
  }

  Widget _sheetButton({
    required String label,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════
//  Bottom sheet de modificación (3 pasos)
// ═════════════════════════════════════════════════════════════════════
enum _ModifyStep { select, route, passenger, done }

class _ModifyResult {
  const _ModifyResult();
}

class _ModifySheet extends StatefulWidget {
  const _ModifySheet({required this.reservation});

  final ReservationModel reservation;

  @override
  State<_ModifySheet> createState() => _ModifySheetState();
}

class _ModifySheetState extends State<_ModifySheet> {
  _ModifyStep _step = _ModifyStep.select;
  DateTime _newDate = DateTime.now().add(const Duration(days: 3));
  String _selectedDest = 'CIEGO DE ÁVILA';
  String _selectedTime = '21:00';
  String _selectedBus = '6005';
  int _selectedFare = 12000;
  String _selectedPaxName = 'Pasajero';

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.outline),
          left: BorderSide(color: AppColors.outline),
          right: BorderSide(color: AppColors.outline),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outline,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (_step != _ModifyStep.select && _step != _ModifyStep.done)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _iconButton(
                      icon: Icons.arrow_back,
                      onTap: () => setState(() => _step = _ModifyStep.select),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _title(),
                        style: TextStyle(
                          color: AppColors.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.reservation.id} · Bus $_selectedBus',
                        style: TextStyle(
                          color: AppColors.link,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                _iconButton(
                  icon: Icons.close,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildStep(),
          ],
        ),
      ),
    );
  }

  String _title() {
    switch (_step) {
      case _ModifyStep.select:
        return 'Modificar reserva';
      case _ModifyStep.route:
        return 'Fecha o destino';
      case _ModifyStep.passenger:
        return 'Eliminar pasajero';
      case _ModifyStep.done:
        return 'Modificación completada';
    }
  }

  Widget _iconButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: AppColors.surfaceInput,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: AppColors.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, color: AppColors.onSurface, size: 18),
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case _ModifyStep.select:
        return _buildSelect();
      case _ModifyStep.route:
        return _buildRoute();
      case _ModifyStep.passenger:
        return _buildPassenger();
      case _ModifyStep.done:
        return _buildDone();
    }
  }

  // ── Paso 1: selección de tipo de modificación ───────────────────────
  Widget _buildSelect() {
    final route = _routeParts(widget.reservation);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceInput.withOpacity(0.7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.outline.withOpacity(0.7)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${route.origin} → ${route.destination}',
                  style: TextStyle(
                    color: AppColors.onSurfaceTertiary,
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                _formatShort(widget.reservation.departure ?? DateTime.now()),
                style: TextStyle(
                  color: AppColors.onSurfaceSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _optionTile(
          icon: Icons.edit_calendar,
          iconBg: AppColors.primary.withOpacity(0.15),
          iconColor: AppColors.link,
          title: 'Cambiar fecha o destino',
          subtitle: '10% penalización · Reprogramación',
          onTap: () => setState(() => _step = _ModifyStep.route),
        ),
        const SizedBox(height: 8),
        _optionTile(
          icon: Icons.person_remove,
          iconBg: const Color(0x26F59E0B),
          iconColor: const Color(0xFFFCD34D),
          title: 'Eliminar un pasajero',
          subtitle: '5% penalización · Reembolso parcial',
          onTap: () => setState(() => _step = _ModifyStep.passenger),
        ),
      ],
    );
  }

  Widget _optionTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surfaceInput,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.outline),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: iconColor.withOpacity(0.3)),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: AppColors.onSurfaceSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: AppColors.onSurfaceSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Paso 2A: cambiar fecha o destino ────────────────────────────────
  Widget _buildRoute() {
    final base = _destOptions[_selectedDest] ?? 24000;
    final penalty = (base * 0.1).round();
    final total = base + penalty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('Nueva fecha de salida'),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _newDate,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
              locale: const Locale('es'),
            );
            if (picked != null && mounted) {
              setState(() => _newDate = picked);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _formatShort(_newDate),
                    style: TextStyle(
                      color: AppColors.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Icon(
                  Icons.calendar_today,
                  color: AppColors.onSurfaceSecondary,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _label('Destino'),
        DropdownButtonFormField<String>(
          value: _selectedDest,
          dropdownColor: AppColors.surfaceInput,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surfaceInput,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.outline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.primary),
            ),
          ),
          style: TextStyle(color: AppColors.onSurface, fontSize: 14),
          items: _destOptions.keys.map((dest) {
            final price = _destOptions[dest]!;
            return DropdownMenuItem(
              value: dest,
              child: Text('$dest (${_formatCup(price)})'),
            );
          }).toList(),
          onChanged: (v) {
            if (v != null) setState(() => _selectedDest = v);
          },
        ),
        const SizedBox(height: 12),
        _label('Horario disponible'),
        Row(
          children: [
            for (final t in const [
              ('06:30', '6012'),
              ('14:15', '6031'),
              ('21:00', '6005'),
            ]) ...[
              Expanded(child: _timeChip(t.$1, t.$2)),
              if (t.$1 != '21:00') const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 12),
        _priceSummary(
          rows: [
            (
              'Penalización por cambio (10%)',
              '+${_formatCup(penalty)}',
              const Color(0xFFFCD34D)
            ),
            ('Nuevo importe total', _formatCup(total), AppColors.link),
          ],
        ),
        const SizedBox(height: 12),
        _confirmButton(
          label: 'Confirmar cambio',
          onTap: () => Navigator.pop(context, const _ModifyResult()),
        ),
      ],
    );
  }

  Widget _timeChip(String time, String bus) {
    final selected = _selectedTime == time;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() {
        _selectedTime = time;
        _selectedBus = bus;
      }),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withOpacity(0.2)
              : AppColors.surfaceInput,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outline,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              time,
              style: TextStyle(
                color: selected
                    ? AppColors.onSurface
                    : AppColors.onSurfaceSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              'Bus $bus',
              style: TextStyle(
                color: selected
                    ? AppColors.link
                    : AppColors.onSurfaceSecondary.withOpacity(0.75),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Paso 2B: eliminar pasajero ──────────────────────────────────────
  Widget _buildPassenger() {
    final pax = _passengers();
    if (pax.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Esta reserva no tiene pasajeros registrados localmente. Usa Cancelar si no viajarás.',
            style: TextStyle(
              color: AppColors.onSurfaceSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 12),
          _confirmButton(
            label: 'Cerrar',
            onTap: () => Navigator.pop(context),
          ),
        ],
      );
    }
    final penalty = (_selectedFare * 0.05).round();
    final refund = _selectedFare - penalty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Selecciona el pasajero que deseas retirar de esta reserva:',
          style: TextStyle(
            color: AppColors.onSurfaceSecondary,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 12),
        for (final p in pax) ...[
          _paxTile(p),
          const SizedBox(height: 8),
        ],
        _priceSummary(
          rows: [
            (
              'Penalización (5%)',
              '-${_formatCup(penalty)}',
              const Color(0xFFFCD34D)
            ),
            ('Reembolso estimado', _formatCup(refund), const Color(0xFF6EE7B7)),
          ],
        ),
        const SizedBox(height: 12),
        _confirmButton(
          label: 'Confirmar eliminación',
          onTap: () => Navigator.pop(context, const _ModifyResult()),
        ),
      ],
    );
  }

  Widget _paxTile(_PaxInfo p) {
    final selected = _selectedPaxName == p.name;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() {
        _selectedPaxName = p.name;
        _selectedFare = p.fare;
      }),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withOpacity(0.15)
              : AppColors.surfaceInput,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outline,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    style: TextStyle(
                      color: AppColors.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${p.role} · ${_formatCup(p.fare)}',
                    style: TextStyle(
                      color: selected
                          ? AppColors.link
                          : AppColors.onSurfaceSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color:
                  selected ? AppColors.primary : AppColors.onSurfaceSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  // ── Paso 3: completado ──────────────────────────────────────────────
  Widget _buildDone() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0x2610B981),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0x6634D399)),
            ),
            child: const Icon(
              Icons.check_circle,
              color: Color(0xFF6EE7B7),
              size: 30,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '¡Reserva actualizada!',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Se aplicaron los cambios y tu tarjeta ya muestra la información actualizada.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.onSurfaceSecondary,
            fontSize: 11,
            height: 15 / 11,
          ),
        ),
        const SizedBox(height: 16),
        _confirmButton(
          label: 'Listo',
          onTap: () => Navigator.pop(context, const _ModifyResult()),
        ),
      ],
    );
  }

  // ── Helpers UI ──────────────────────────────────────────────────────
  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: AppColors.onSurfaceSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _priceSummary({
    required List<(String, String, Color)> rows,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput.withOpacity(0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outline.withOpacity(0.8)),
      ),
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Container(
              padding: EdgeInsets.only(top: i > 0 ? 6 : 0),
              decoration: i > 0
                  ? BoxDecoration(
                      border: Border(
                        top: BorderSide(
                            color: AppColors.outline.withOpacity(0.6)),
                      ),
                    )
                  : null,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].$1,
                      style: TextStyle(
                        color: i == rows.length - 1
                            ? AppColors.onSurface
                            : AppColors.onSurfaceSecondary,
                        fontSize: i == rows.length - 1 ? 14 : 11,
                        fontWeight: i == rows.length - 1
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  Text(
                    rows[i].$2,
                    style: TextStyle(
                      color: rows[i].$3,
                      fontSize: i == rows.length - 1 ? 14 : 11,
                      fontWeight: i == rows.length - 1
                          ? FontWeight.w600
                          : FontWeight.w400,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _confirmButton({required String label, required VoidCallback onTap}) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle,
                  size: 18, color: AppColors.onPrimary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.onPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Datos de ejemplo ────────────────────────────────────────────────
  static const Map<String, int> _destOptions = {
    'CIEGO DE ÁVILA': 24000,
    'CAMAGÜEY': 26000,
    'SANTA CLARA': 18500,
    'SANTIAGO DE CUBA': 31000,
  };

  List<_PaxInfo> _passengers() {
    try {
      final dyn = widget.reservation as dynamic;
      final pax = dyn.passengers;
      if (pax is List && pax.isNotEmpty) {
        return pax.map<_PaxInfo>((p) {
          final pd = p as dynamic;
          final name = '${pd.name ?? ''} ${pd.lastName ?? ''}'.trim();
          final type = (pd.type ?? pd.typeAge ?? 'adult').toString();
          final fare = (pd.fare ?? pd.amount ?? _selectedFare) as num;
          return _PaxInfo(
            name: name.isEmpty ? 'Pasajero' : name,
            role: type.toLowerCase().contains('child') ? 'Niño' : 'Adulto',
            fare: fare.toInt(),
          );
        }).toList();
      }
    } catch (_) {}
    return const [];
  }

  String _formatCup(num n) {
    final s = n.toInt().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(' ');
      buf.write(s[i]);
    }
    return '${buf.toString()} CUP';
  }

  String _formatShort(DateTime d) {
    const days = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'];
    const months = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    return '${days[d.weekday % 7]} ${d.day} ${months[d.month - 1]}';
  }

  ({String origin, String destination}) _routeParts(ReservationModel r) {
    final label = r.routeLabel;
    for (final sep in const ['→', '->', ' - ', '—', '–']) {
      final i = label.indexOf(sep);
      if (i != -1) {
        return (
          origin: label.substring(0, i).trim(),
          destination: label.substring(i + sep.length).trim(),
        );
      }
    }
    return (origin: label, destination: '');
  }
}

class _PaxInfo {
  const _PaxInfo({required this.name, required this.role, required this.fare});
  final String name;
  final String role;
  final int fare;
}

// ═════════════════════════════════════════════════════════════════════
//  Estilos y pintores auxiliares
// ═════════════════════════════════════════════════════════════════════
class _StatusStyle {
  const _StatusStyle({
    required this.color,
    required this.bgColor,
    required this.borderColor,
    required this.label,
    required this.barColor,
  });
  final Color color;
  final Color bgColor;
  final Color borderColor;
  final String label;
  final Color barColor;
}

class _DotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withOpacity(0.06);
    const spacing = 16.0;
    for (double y = 0; y < size.height; y += spacing) {
      for (double x = 0; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DashedLine extends StatelessWidget {
  const _DashedLine({required this.width, required this.color});
  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width == double.infinity ? null : width,
      height: 1,
      child: CustomPaint(painter: _DashPainter(color: color)),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dash = 3.0;
    const gap = 3.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dash, 0), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter oldDelegate) =>
      oldDelegate.color != color;
}

// ═════════════════════════════════════════════════════════════════════
//  Logo PEDROCARR (SVG inline del HTML)
// ═════════════════════════════════════════════════════════════════════
const String _kLogoP = '''
<svg viewBox="25 95 350 350" xmlns="http://www.w3.org/2000/svg">
  <rect x="25" y="95" width="350" height="350" fill="#141E33"/>
  <path d="M208.759 214.569V191.604L261.272 226.006L208.726 260.443V239.137C188.183 238.532 91.9495 240.606 90.8281 335.18V424.494H172.305V340.394H198.925C214.359 340.581 229.71 338.112 244.306 333.094C257.524 328.497 269.549 321.008 279.505 311.172C289.635 300.949 297.405 288.633 302.268 275.087C307.65 260.779 310.341 244.333 310.341 225.748V224.862C310.341 206.57 307.65 190.497 302.268 176.645C296.885 162.793 289.41 151.276 279.841 142.096C269.995 132.79 258.218 125.768 245.349 121.531C231.893 116.934 217.005 114.642 200.686 114.657H90.8281V118.526C91.8598 213.156 188.16 215.23 208.737 214.602" fill="white"/>
</svg>
''';
