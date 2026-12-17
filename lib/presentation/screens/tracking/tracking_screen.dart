import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/location/geo_utils.dart';
import '../../../core/location/gps_service.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../data/models/reservation_model.dart';
import '../../../presentation/providers/tracking_provider.dart';
import 'offline_route_map.dart';

/// Pantalla de **seguimiento en vivo del trayecto**.
///
/// Combina cuatro fuentes para el tracking en tiempo real:
///  - **origen y destino** de la reserva (itinerario oficial),
///  - **paradas probables** inferidas del grafo vial cubano (offline),
///  - **GPS del usuario en vivo** (stream real de geolocator, con
///    precisión y velocidad en tiempo real),
///  - **reloj** → posición estimada del bus sobre la ruta, con su
///    velocidad calculada en tiempo real (Δkm/Δt, como un GPS).
///
/// El mapa es **100 % offline**: se dibuja con un canvas propio (sin
/// Leaflet, tiles ni APIs externas). Solo se muestran los datos que la
/// app posee realmente; los que la API de PEDROCARR no ofrece (chófer,
/// vehículo, matrícula, asientos, teléfono) no aparecen.
class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key, required this.reservation});

  final ReservationModel reservation;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<TrackingProvider>(
      create: (_) => TrackingProvider(reservation: reservation),
      child: const _TrackingView(),
    );
  }
}

class _TrackingView extends StatefulWidget {
  const _TrackingView();

  @override
  State<_TrackingView> createState() => _TrackingViewState();
}

class _TrackingViewState extends State<_TrackingView> {
  bool _isFullscreen = false;

  Color _phaseColor(TrackingPhase phase) {
    switch (phase) {
      case TrackingPhase.waiting:
        return AppColors.warning;
      case TrackingPhase.boarding:
        return AppColors.link;
      case TrackingPhase.enRoute:
        return AppColors.success;
      case TrackingPhase.arrived:
      case TrackingPhase.scheduleUnknown:
        return AppColors.onSurfaceSecondary;
    }
  }

  String? _nextStopLabel(TrackingProvider t) {
    final route = t.route;
    if (route == null) return null;
    switch (t.phase) {
      case TrackingPhase.enRoute:
        final next = t.busNextPoint;
        if (next == null) return null;
        final (p, km) = next;
        return km < 0.3
            ? 'Llegando a ${p.name}'
            : '${p.name} · ${GeoUtils.formatKm(km)}';
      case TrackingPhase.waiting:
      case TrackingPhase.boarding:
        final terminal = t.reservation.terminal;
        return 'Sale desde ${terminal.isNotEmpty ? terminal : t.reservation.originName}';
      case TrackingPhase.arrived:
        return 'En ${route.points.last.name}';
      case TrackingPhase.scheduleUnknown:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<TrackingProvider>();
    final media = MediaQuery.of(context);
    final sheetHeight =
        (media.size.height * 0.56).clamp(320.0, 620.0).toDouble();

    return Scaffold(
      backgroundColor: AppColors.surfaceHeader,
      body: Column(
        children: [
          Expanded(
            child: OfflineRouteMap(
              route: t.route,
              busPoint: t.busPoint,
              busSpeedKmh: t.busSpeedKmh,
              busHeadingRad: t.busHeadingRad,
              busKm: t.busKm,
              userPoint: t.userPoint,
              phaseLabel: t.phaseLabel,
              phaseColor: _phaseColor(t.phase),
              codeLabel: t.reservation.code,
              nextStopLabel: _nextStopLabel(t),
              isFullscreen: _isFullscreen,
              onToggleFullscreen: () =>
                  setState(() => _isFullscreen = !_isFullscreen),
              onBack: () => Navigator.of(context).maybePop(),
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            height: _isFullscreen ? 0 : sheetHeight,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.xl),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainer,
                  border: Border(top: BorderSide(color: AppColors.outline)),
                ),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(
                    left: AppSpacing.lg,
                    right: AppSpacing.lg,
                    top: AppSpacing.sm,
                    bottom: media.padding.bottom + AppSpacing.xl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.outline,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _EtaHeader(t: t, phaseColor: _phaseColor(t.phase)),
                      const SizedBox(height: AppSpacing.md),
                      if (t.route != null) ...[
                        _ProgressCard(t: t),
                        const SizedBox(height: AppSpacing.md),
                        _StopChips(t: t),
                        const SizedBox(height: AppSpacing.md),
                      ] else ...[
                        _NoRouteCard(reservation: t.reservation),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      _ReservationCard(reservation: t.reservation),
                      const SizedBox(height: AppSpacing.md),
                      _UserLocationCard(t: t),
                      const SizedBox(height: AppSpacing.md),
                      _FootnoteCard(),
                      const SizedBox(height: AppSpacing.lg),
                      _ActionsCard(t: t),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EtaHeader extends StatelessWidget {
  const _EtaHeader({required this.t, required this.phaseColor});

  final TrackingProvider t;
  final Color phaseColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final route = t.route;
    final hasSchedule = t.reservation.departureTime.contains(':');

    final String detail;
    if (route == null) {
      detail = 'Sin itinerario para este trayecto';
    } else {
      switch (t.phase) {
        case TrackingPhase.enRoute:
          final ahead = _stopsAheadCount(t);
          detail = 'Faltan ${GeoUtils.formatKm(t.remainingKm)}'
              '${ahead > 0 ? ' · quedan $ahead paradas' : ' · directo al destino'}';
          break;
        case TrackingPhase.waiting:
        case TrackingPhase.boarding:
          detail = 'Sale ${DateFormatter.time(route.departure)} desde '
              '${t.reservation.terminal.isNotEmpty ? t.reservation.terminal : t.reservation.originName}'
              ' · ${GeoUtils.formatKm(route.totalKm)} de ruta';
          break;
        case TrackingPhase.arrived:
          detail = 'Viaje finalizado';
          break;
        case TrackingPhase.scheduleUnknown:
          detail = 'Horario no disponible';
          break;
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Llegada estimada a ${t.reservation.destinationName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    hasSchedule && route != null ? t.arrivalTimeLabel : '--:--',
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      t.etaRemainingLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.link,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.surfaceInput,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                t.phaseLabel.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: phaseColor,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                '${t.progressPercent}%',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  int _stopsAheadCount(TrackingProvider t) {
    final route = t.route;
    if (route == null) return 0;
    var c = 0;
    for (var i = 1; i < route.points.length - 1; i++) {
      if (t.busKm < route.cumulativeKm[i]) c++;
    }
    return c;
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.t});

  final TrackingProvider t;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final route = t.route!;
    final pct = t.progressPercent / 100.0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ORIGEN',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(letterSpacing: 0.6),
                    ),
                    Text(
                      route.points.first.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 3,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.easeOut,
                          width: constraints.maxWidth * pct,
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'DESTINO',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(letterSpacing: 0.6),
                    ),
                    Text(
                      route.points.last.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StopChips extends StatelessWidget {
  const _StopChips({required this.t});

  final TrackingProvider t;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final route = t.route!;
    final showTimes = t.reservation.departureTime.contains(':');

    var nextIdx = -1;
    for (var i = 0; i < route.points.length; i++) {
      if (t.busKm < route.cumulativeKm[i]) {
        nextIdx = i;
        break;
      }
    }

    return SizedBox(
      height: 30,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: route.points.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, i) {
          final p = route.points[i];
          final passed = i <= nextIdx - 1 || (nextIdx == -1 && t.busKm > 0);
          final isNext = i == nextIdx;

          final Color bg;
          final Color border;
          final Color fg;
          final IconData icon;
          if (isNext) {
            bg = AppColors.primary.withOpacity(0.15);
            border = AppColors.primary.withOpacity(0.40);
            fg = AppColors.link;
            icon = Icons.directions_bus;
          } else if (passed) {
            bg = AppColors.surfaceContainer;
            border = AppColors.outline;
            fg = AppColors.onSurfaceSecondary;
            icon = Icons.check_circle;
          } else {
            bg = AppColors.surfaceContainer;
            border = AppColors.outline;
            fg = AppColors.onSurfaceSecondary;
            icon = Icons.circle_outlined;
          }

          final time = showTimes
              ? ' ${p.estimated ? '~' : ''}${p.timeLabel(route.departure)}'
              : '';
          final iconColor = isNext
              ? AppColors.link
              : (passed ? AppColors.success : AppColors.onSurfaceSecondary);

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: iconColor),
                const SizedBox(width: 4),
                Text(
                  '${p.name}$time',
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: fg,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({required this.reservation});

  final ReservationModel reservation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final names = reservation.passengers
        .where((p) => p.firstName.trim().isNotEmpty)
        .map((p) => '${p.firstName} ${p.lastName}'.trim())
        .join(' · ');

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.outline),
            ),
            child: const Icon(Icons.confirmation_number_outlined,
                size: 24, color: AppColors.link),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reservation.code.isNotEmpty
                      ? 'Reserva ${reservation.code}'
                      : 'Tu reserva',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '${reservation.originName} → ${reservation.destinationName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
                if (reservation.departure != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Salida: ${DateFormatter.shortDate(reservation.departure!)}'
                    '${reservation.departureTime.isNotEmpty ? ' · ${reservation.departureTime}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall,
                  ),
                ],
                if (names.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    names,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.onSurfaceTertiary,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 2),
                  Text(
                    '${reservation.passengersCount} pasajero'
                    '${reservation.passengersCount == 1 ? '' : 's'}',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
                if (reservation.terminal.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Terminal: ${reservation.terminal}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.onSurfaceTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: AppColors.outline),
            ),
            child: Column(
              children: [
                Text(
                  '${reservation.passengersCount}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.link,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  'pax',
                  style: theme.textTheme.labelSmall?.copyWith(fontSize: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserLocationCard extends StatelessWidget {
  const _UserLocationCard({required this.t});

  final TrackingProvider t;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final point = t.userPoint;
    final issue = t.permissionIssue;

    final Widget content;
    if (issue != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(permissionRationale(issue, feature: 'la ubicación'),
              style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _ActionButton(
                label: 'Reintentar',
                icon: Icons.refresh,
                onPressed: () => t.retryLocation(),
                variant: _ButtonVariant.filled,
              ),
              const SizedBox(width: AppSpacing.md),
              _ActionButton(
                label: 'Ajustes',
                icon: Icons.settings_outlined,
                onPressed: () => GpsService.instance.openLocationSettings(),
                variant: _ButtonVariant.outlined,
              ),
            ],
          ),
        ],
      );
    } else if (point == null) {
      content = Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: AppSpacing.md),
          Text('Localizando tu posición…', style: theme.textTheme.bodySmall),
        ],
      );
    } else {
      final accuracy = point.accuracy ?? 0;
      final speed = t.userSpeedKmh;
      final fixAt = point.timestamp;
      final route = t.route;

      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              if (accuracy > 0)
                Text('Precisión ±${accuracy.round()} m',
                    style: theme.textTheme.bodySmall),
              if (speed != null && speed > 1)
                Text('Velocidad GPS ${speed.toStringAsFixed(0)} km/h',
                    style: theme.textTheme.bodySmall),
              if (fixAt != null)
                Text('Actualizado ${DateFormatter.time(fixAt)}',
                    style: theme.textTheme.bodySmall),
            ],
          ),
          if (route != null && t.distanceToOriginKm != null) ...[
            const Divider(height: AppSpacing.lg),
            _InfoLine(
              icon: Icons.trip_origin,
              text: t.distanceToOriginKm! < 0.05
                  ? 'Ya estás en la terminal de salida '
                      '(${t.reservation.terminal.isNotEmpty ? t.reservation.terminal : t.reservation.originName}).'
                  : 'Estás a ${GeoUtils.formatKm(t.distanceToOriginKm!)} de la terminal de salida '
                      '(${t.reservation.terminal.isNotEmpty ? t.reservation.terminal : t.reservation.originName}).',
              theme: theme,
            ),
            if (t.distanceToOriginKm! >= 0.05)
              _InfoLine(
                icon: Icons.directions_car_outlined,
                text:
                    'Llegada estimada en auto: ${GeoUtils.formatMinutes((t.distanceToOriginKm! / 40 * 60).round())}'
                    ' · a pie: ${GeoUtils.formatMinutes((t.distanceToOriginKm! / 5 * 60).round())}',
                theme: theme,
              ),
            if (t.userOnRoute)
              _InfoLine(
                icon: Icons.directions_bus,
                text: t.busToUserKm == null || t.busToUserKm! < 0.2
                    ? 'Vas sobre la ruta del bus.'
                    : (t.userAlongKm < t.busKm
                        ? 'Vas sobre la ruta: el bus va ${GeoUtils.formatKm(t.busToUserKm!)} por delante de ti.'
                        : 'Vas sobre la ruta: el bus va ${GeoUtils.formatKm(t.busToUserKm!)} detrás de ti.'),
                theme: theme,
              ),
            if (t.nearestStop != null)
              _InfoLine(
                icon: Icons.place_outlined,
                text:
                    'Punto más cercano: ${t.nearestStop!.$1.name} (${GeoUtils.formatKm(t.nearestStop!.$2)}).',
                theme: theme,
              ),
          ],
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.my_location, size: 18, color: AppColors.link),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Tu ubicación',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (t.userPoint != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'EN VIVO',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          content,
        ],
      ),
    );
  }
}

class _NoRouteCard extends StatelessWidget {
  const _NoRouteCard({required this.reservation});

  final ReservationModel reservation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.alt_route, size: 18, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'No pudimos resolver el trazado vial de '
              '${reservation.originName} → ${reservation.destinationName} en el '
              'catálogo offline, pero tu ubicación GPS sigue activa para llegar '
              'a la terminal a tiempo.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _FootnoteCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          _LegendRow(
            icon: Icons.info_outline,
            text: 'La posición del bus es una estimación según el itinerario; '
                'PEDROCARR aún no transmite el GPS del vehículo. Su velocidad '
                'se calcula en tiempo real (Δkm/Δt), igual que la del GPS.',
            theme: theme,
          ),
          const SizedBox(height: AppSpacing.sm),
          _LegendRow(
            icon: Icons.cloud_off,
            text: 'Mapa 100 % offline: la ruta se dibuja con el catálogo vial '
                'local y tu GPS, sin conexión ni APIs externas. Las paradas '
                'intermedias son ciudades probables de paso.',
            theme: theme,
          ),
        ],
      ),
    );
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard({required this.t});

  final TrackingProvider t;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preDeparture =
        t.phase == TrackingPhase.waiting || t.phase == TrackingPhase.boarding;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                label: 'Ver pase QR',
                icon: Icons.qr_code_2,
                onPressed: () => _showQrSheet(context),
                variant: _ButtonVariant.outlined,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _ActionButton(
                label: 'Compartir ruta',
                icon: Icons.share_location,
                onPressed: () => _shareStatus(context),
                variant: _ButtonVariant.filled,
              ),
            ),
          ],
        ),
        if (preDeparture) ...[
          const SizedBox(height: AppSpacing.sm),
          _ActionButton(
            label: 'Cómo llegar a la terminal',
            icon: Icons.map_outlined,
            onPressed: t.userPoint == null ? null : () => _openMaps(context),
            variant: _ButtonVariant.outlined,
          ),
          if (t.userPoint == null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                'Activa tu ubicación para calcular la ruta a la terminal.',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall,
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _showQrSheet(BuildContext context) async {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final reservation = t.reservation;

    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.xl,
          right: AppSpacing.xl,
          top: AppSpacing.lg,
          bottom: media.padding.bottom + AppSpacing.lg,
        ),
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
                size: 180,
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
            const SizedBox(height: AppSpacing.md),
            Text(
              reservation.code.isNotEmpty
                  ? 'Reserva ${reservation.code}'
                  : 'Pase de abordar',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Muestra este código al subir al bus',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareStatus(BuildContext context) async {
    final route = t.route;
    final user = t.userPoint;
    final r = t.reservation;

    final buffer = StringBuffer('PEDROCARR — Seguimiento en vivo')
      ..writeln()
      ..writeln('${r.originName} → ${r.destinationName}');
    if (r.departure != null) {
      buffer
        ..write('Salida: ${DateFormatter.shortDate(r.departure!)}')
        ..writeln(r.departureTime.isNotEmpty ? ' · ${r.departureTime}' : '');
    }

    buffer
      ..writeln(
          'Estado: ${t.phaseLabel} · ${t.progressPercent} % del trayecto');
    if (route != null) {
      final next = t.busNextPoint;
      if (t.phase == TrackingPhase.enRoute && next != null) {
        buffer.writeln(
            'Bus (estimado): a ${GeoUtils.formatKm(next.$2)} de ${next.$1.name}'
            '${t.busSpeedKmh != null ? ' · ${t.busSpeedKmh!.round()} km/h' : ''}');
      }
      if (t.phase == TrackingPhase.enRoute) {
        buffer.writeln(
            'Llegada estimada: ${t.arrivalTimeLabel} (${GeoUtils.formatKm(t.remainingKm)} restantes)');
      }
    }
    if (user != null) {
      buffer.writeln(
          'Mi ubicación GPS: ${user.latitude.toStringAsFixed(5)}, ${user.longitude.toStringAsFixed(5)}');
    }
    if (r.code.isNotEmpty) {
      buffer.writeln('Reserva: ${r.code}');
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (context.mounted) {
      showAppToast(context, 'Resumen del viaje copiado al portapapeles');
    }
  }

  Future<void> _openMaps(BuildContext context) async {
    final user = t.userPoint!;
    final destination = t.reservation.terminal.isNotEmpty
        ? t.reservation.terminal
        : '${t.reservation.originName}, Cuba';
    final ok = await GpsService.instance
        .openMapsDirections(origin: user, destination: destination);
    if (!context.mounted) return;
    if (!ok) {
      showAppToast(context, 'No se pudo abrir Google Maps.');
    }
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.text,
    required this.theme,
  });

  final IconData icon;
  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.link),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.icon,
    required this.text,
    required this.theme,
  });

  final IconData icon;
  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.onSurfaceSecondary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.labelSmall?.copyWith(height: 1.35),
          ),
        ),
      ],
    );
  }
}

// Widget auxiliar para botones de acción
enum _ButtonVariant { filled, outlined }

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    this.onPressed,
    this.variant = _ButtonVariant.filled,
    this.height = 44,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final _ButtonVariant variant;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isFilled = variant == _ButtonVariant.filled;
    final bgColor = isFilled ? AppColors.primary : AppColors.surfaceInput;
    final fgColor = isFilled ? AppColors.onSurface : AppColors.onSurface;
    final borderColor = isFilled ? AppColors.primary : AppColors.outline;

    return SizedBox(
      height: height,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
