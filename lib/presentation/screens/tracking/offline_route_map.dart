import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/location/gps_service.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../data/models/route_point_model.dart';

/// Mapa **100 % offline** del seguimiento en vivo.
///
/// No usa Leaflet, tiles de OpenStreetMap ni ninguna API externa: la
/// cartografía se dibuja con un [CustomPainter] sobre un canvas oscuro
/// con retícula (look de mapa), la polilínea de la ruta vial (origen →
/// paradas probables → destino), los pines de los extremos, el marcador
/// animado del bus (rotado según su rumbo, con anillos pulsantes y la
/// velocidad calculada en tiempo real) y el marcador GPS del usuario
/// (con su círculo de precisión).
///
/// Gestos: arrastre con un dedo (pan), pellizco con dos (zoom), botones
/// +/−, rencentrado (alternar bus ↔ ruta completa) y pantalla completa.
/// Todo funciona sin conexión: los datos provienen del catálogo vial
/// local y del GPS del dispositivo.
class OfflineRouteMap extends StatefulWidget {
  const OfflineRouteMap({
    super.key,
    required this.route,
    required this.busPoint,
    required this.busSpeedKmh,
    required this.busHeadingRad,
    required this.busKm,
    required this.userPoint,
    required this.phaseLabel,
    required this.phaseColor,
    required this.codeLabel,
    required this.nextStopLabel,
    required this.isFullscreen,
    required this.onToggleFullscreen,
    required this.onBack,
  });

  /// Ruta vial resuelta (origen → paradas → destino) o `null`.
  final TrackingRouteModel? route;

  /// Posición estimada del bus (tiempo real).
  final GeoPoint? busPoint;

  /// Velocidad del bus en km/h, calculada en tiempo real (Δkm/Δt).
  final double? busSpeedKmh;

  /// Rumbo del bus (radianes; 0 = norte, sentido horario).
  final double busHeadingRad;

  /// Avance del bus sobre la ruta en km (para partir la polilínea).
  final double busKm;

  /// Posición GPS real del usuario (tiempo real).
  final GeoPoint? userPoint;

  /// Estado del viaje («En ruta», «Por salir»…).
  final String phaseLabel;
  final Color phaseColor;

  /// Código de la reserva para el chip del badge (puede ser vacío).
  final String codeLabel;

  /// Texto del chip «Próxima parada» (null → oculto).
  final String? nextStopLabel;

  final bool isFullscreen;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onBack;

  @override
  State<OfflineRouteMap> createState() => _OfflineRouteMapState();
}

class _OfflineRouteMapState extends State<OfflineRouteMap>
    with TickerProviderStateMixin {
  // ── Proyección (km-space equirectangular local) ────────────────────
  late double _cosRefLat;
  double _refLat = 21.9; // centro aproximado de Cuba por defecto
  List<Offset> _routeKm = const [];

  // ── Cámara ─────────────────────────────────────────────────────────
  Offset _centerKm = const Offset(-8777.0, 2408.0); // se ajusta en init
  double _scale = 1.2; // px por km
  bool _follow = true;
  double _w = 0;
  double _h = 0;

  // ── Animaciones ────────────────────────────────────────────────────
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  Offset? _busFromKm;
  Offset? _busToKm;
  Offset? _userKm;

  // Datos del gesto en curso.
  Offset? _gestureKmAnchor;
  Offset? _gestureAnchorFocal;
  double _scaleAtGestureStart = 1;

  static const double _minScale = 0.3;
  static const double _maxScale = 90;

  // ── Ciclo de vida ──────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _prepareProjection();
    _centerKm = _kmOf(const GeoPoint(21.9, -79.0));
    final user = widget.userPoint;
    if (user != null) {
      _userKm = _kmOf(user);
      _centerKm = _userKm!;
      _scale = 10;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initCamera();
    });
  }

  @override
  void didUpdateWidget(OfflineRouteMap old) {
    super.didUpdateWidget(old);
    if (old.route != widget.route) _prepareProjection();

    final bus = widget.busPoint;
    if (bus != null && old.busPoint != bus) {
      final target = _kmOf(bus);
      _busFromKm = _displayBusKm() ?? target;
      _busToKm = target;
      _move.forward(from: 0);
    } else if (bus == null) {
      _busFromKm = null;
      _busToKm = null;
    }

    final user = widget.userPoint;
    if (user != null) _userKm = _kmOf(user);

    if (old.route != widget.route) _initCamera();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _move.dispose();
    super.dispose();
  }

  // ── Proyección ─────────────────────────────────────────────────────

  void _prepareProjection() {
    final route = widget.route;
    if (route != null && route.points.isNotEmpty) {
      // Media aritmética real de las latitudes (antes se usaba un
      // `reduce((a, b) => (a + b) / 2)` que pesa más los últimos nodos
      // y sesga _refLat en rutas largas norte-sur).
      var sum = 0.0;
      for (final p in route.points) {
        sum += p.latitude;
      }
      _refLat = sum / route.points.length;
    } else if (widget.userPoint != null) {
      _refLat = widget.userPoint!.latitude;
    }
    _cosRefLat = math.cos(_refLat * math.pi / 180);

    if (route != null) {
      _routeKm = [for (final p in route.points) _kmOf(p.geo)];
    } else {
      _routeKm = const [];
    }
  }

  /// Convierte una coordenada a km-space: x = este, y = norte.
  Offset _kmOf(GeoPoint p) =>
      Offset(p.longitude * 111.32 * _cosRefLat, p.latitude * 110.57);

  /// Posición del bus interpolada entre la muestra anterior y la
  /// actual (movimiento suave).
  Offset? _displayBusKm() {
    final to = _busToKm;
    if (to == null) return null;
    final from = _busFromKm;
    if (from == null || !_move.isAnimating && _move.value >= 1) return to;
    final t = Curves.easeOutCubic.transform(_move.value);
    return Offset.lerp(from, to, t);
  }

  // ── Cámara ─────────────────────────────────────────────────────────

  Offset _screenOf(Offset km) => Offset(
        _w / 2 + (km.dx - _centerKm.dx) * _scale,
        _h / 2 - (km.dy - _centerKm.dy) * _scale,
      );

  Offset _kmAtScreen(Offset px,
          {required Offset center, required double scale}) =>
      Offset(
        center.dx + (px.dx - _w / 2) / scale,
        center.dy - (px.dy - _h / 2) / scale,
      );

  void _initCamera() {
    if (_w <= 0 || _h <= 0) return;
    final route = widget.route;
    if (route == null || _routeKm.isEmpty) {
      final user = _userKm;
      if (user != null) {
        _centerKm = user;
        _scale = 12;
      }
      return;
    }

    // Vista inicial centrada en el bus (estimado) o en el usuario, con
    // zoom de «ciudad» — igual que el diseño de referencia.
    final busKmPos = _displayBusKm() ?? _userKm ?? _routeKm.first;
    _centerKm = busKmPos;
    _scale = _fitScale().clamp(2.5, 30).toDouble();
    _follow = true;
  }

  double _fitScale() {
    if (_routeKm.isEmpty || _w <= 0 || _h <= 0) return 12;
    var minX = double.infinity, maxX = double.negativeInfinity;
    var minY = double.infinity, maxY = double.negativeInfinity;
    for (final k in _routeKm) {
      minX = math.min(minX, k.dx);
      maxX = math.max(maxX, k.dx);
      minY = math.min(minY, k.dy);
      maxY = math.max(maxY, k.dy);
    }
    final wKm = math.max(1e-6, maxX - minX);
    final hKm = math.max(1e-6, maxY - minY);
    return math.min(_w / wKm, _h / hKm) * 0.78;
  }

  void _zoomBy(double factor) {
    setState(() {
      _scale = (_scale * factor).clamp(_minScale, _maxScale).toDouble();
    });
  }

  // ── Gestos (pan + pinch, sin APIs externas) ────────────────────────

  void _onScaleStart(ScaleStartDetails details) {
    _scaleAtGestureStart = _scale;
    _gestureAnchorFocal = details.localFocalPoint;
    _gestureKmAnchor = _kmAtScreen(
      details.localFocalPoint,
      center: _centerKm,
      scale: _scale,
    );
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_gestureKmAnchor == null || _w <= 0) return;
    // Solo un gesto real de pan/pellizco suelta el seguimiento del bus.
    final moved = (details.localFocalPoint -
            (_gestureAnchorFocal ?? details.localFocalPoint))
        .distance;
    if (moved > 2 || details.pointerCount > 1) {
      _follow = false;
    }
    final newScale = (_scaleAtGestureStart * details.scale)
        .clamp(_minScale, _maxScale)
        .toDouble();
    final anchor = _gestureKmAnchor!;
    final focal = details.localFocalPoint;
    setState(() {
      _scale = newScale;
      // El punto del mapa que estaba bajo el dedo al empezar sigue
      // bajo el foco actual: pan + pellizco coherentes.
      _centerKm = anchor -
          Offset(
            (focal.dx - _w / 2) / newScale,
            -(focal.dy - _h / 2) / newScale,
          );
    });
  }

  // ── Botón de recentrado: bus ↔ vista de ruta completa ───────────────

  void _onRecenter() {
    if (_follow && _routeKm.length >= 2) {
      // Vista general de toda la ruta.
      setState(() {
        _follow = false;
        _scale = _fitScale();
        _centerKm = _routeBoundsCenter();
      });
      showAppToast(context, 'Mostrando la ruta completa');
    } else {
      final busKmPos = _displayBusKm();
      final target = busKmPos ?? _userKm;
      if (target == null) return;
      setState(() {
        _follow = true;
        _centerKm = target;
        _scale = math.max(_scale, _fitScale().clamp(2.5, 30).toDouble());
      });
      showAppToast(
        context,
        busKmPos != null
            ? 'Centrado en el bus (posición estimada)'
            : 'Centrado en tu posición GPS',
      );
    }
  }

  Offset _routeBoundsCenter() {
    if (_routeKm.isEmpty) return _centerKm;
    var minX = double.infinity, maxX = double.negativeInfinity;
    var minY = double.infinity, maxY = double.negativeInfinity;
    for (final k in _routeKm) {
      minX = math.min(minX, k.dx);
      maxX = math.max(maxX, k.dx);
      minY = math.min(minY, k.dy);
      maxY = math.max(maxY, k.dy);
    }
    return Offset((minX + maxX) / 2, (minY + maxY) / 2);
  }

  // ── UI ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    return LayoutBuilder(
      builder: (context, constraints) {
        _w = constraints.maxWidth;
        _h = constraints.maxHeight;

        return GestureDetector(
          onScaleStart: _onScaleStart,
          onScaleUpdate: _onScaleUpdate,
          child: Stack(
            children: [
              // ── Canvas del mapa (offline) ────────────────────────
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pulse, _move]),
                  builder: (context, _) {
                    final busKmPos = _displayBusKm();
                    if (_follow) {
                      final focus = busKmPos ?? _userKm;
                      if (focus != null) _centerKm = focus;
                    }
                    return CustomPaint(
                      painter: _RouteMapPainter(
                        centerKm: _centerKm,
                        scale: _scale,
                        size: Size(_w, _h),
                        route: widget.route,
                        routeKm: _routeKm,
                        busKm: widget.busKm,
                        busKmPos: busKmPos,
                        busHeadingRad: widget.busHeadingRad,
                        busSpeedKmh: widget.busSpeedKmh,
                        userKm: _userKm,
                        userAccuracyKm:
                            (widget.userPoint?.accuracy ?? 0) / 1000.0,
                        pulse: _pulse.value,
                      ),
                    );
                  },
                ),
              ),

              // ── Navegación flotante superior ──────────────────────
              Positioned(
                top: topInset + 10,
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                child: Row(
                  children: [
                    _RoundButton(
                      icon: Icons.arrow_back,
                      onTap: widget.onBack,
                    ),
                    const Spacer(),
                    Flexible(
                        child: _LiveBadge(
                      label: widget.phaseLabel,
                      color: widget.phaseColor,
                      codeLabel: widget.codeLabel,
                    )),
                    const Spacer(),
                    _RoundButton(
                      icon: Icons.my_location,
                      iconColor: AppColors.link,
                      onTap: _onRecenter,
                    ),
                  ],
                ),
              ),

              // ── Chip «Próxima parada» (abajo-izquierda) ───────────
              if (widget.nextStopLabel != null)
                Positioned(
                  bottom: 12,
                  left: AppSpacing.lg,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 6,
                    ),
                    decoration: _overlayDecoration(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.near_me,
                            size: 15, color: AppColors.link),
                        const SizedBox(width: AppSpacing.sm),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'PRÓXIMA PARADA',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.6,
                                color: AppColors.onSurfaceSecondary,
                              ),
                            ),
                            Text(
                              widget.nextStopLabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.onSurface,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

              // ── Chip «Mapa offline» (arriba, bajo el badge) ───────
              Positioned(
                top: topInset + 58,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainer.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(color: AppColors.outline),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.cloud_off,
                            size: 11, color: AppColors.onSurfaceSecondary),
                        SizedBox(width: 4),
                        Text(
                          'Mapa offline · sin conexión',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onSurfaceSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Controles de zoom + pantalla completa ─────────────
              Positioned(
                bottom: 44,
                right: AppSpacing.lg,
                child: Column(
                  children: [
                    _ZoomGroup(
                      children: [
                        _SquareButton(
                          icon: widget.isFullscreen
                              ? Icons.fullscreen_exit
                              : Icons.fullscreen,
                          iconColor: AppColors.link,
                          tooltip: widget.isFullscreen
                              ? 'Salir de pantalla completa'
                              : 'Ver mapa en pantalla completa',
                          onTap: widget.onToggleFullscreen,
                        ),
                        _SquareButton(
                          icon: Icons.add,
                          tooltip: 'Acercar',
                          onTap: () => _zoomBy(1.35),
                        ),
                        _SquareButton(
                          icon: Icons.remove,
                          tooltip: 'Alejar',
                          onTap: () => _zoomBy(0.74),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  BoxDecoration _overlayDecoration() => BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      );
}

// ── Botones flotantes ────────────────────────────────────────────────

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, this.iconColor, required this.onTap});

  final IconData icon;
  final Color? iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceContainer,
      shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, size: 20, color: iconColor ?? AppColors.onSurface),
        ),
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.icon,
    required this.onTap,
    this.iconColor,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color? iconColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final btn = InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(icon, size: 18, color: iconColor ?? AppColors.onSurface),
      ),
    );
    if (tooltip == null) return btn;
    return Tooltip(message: tooltip!, child: btn);
  }
}

class _ZoomGroup extends StatelessWidget {
  const _ZoomGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: const BorderSide(color: AppColors.outline),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.outline,
                indent: 8,
                endIndent: 8,
              ),
          ],
        ],
      ),
    );
  }
}

/// Badge «EN VIVO» con punto pulsante + estado + código de reserva.
class _LiveBadge extends StatefulWidget {
  const _LiveBadge({
    required this.label,
    required this.color,
    required this.codeLabel,
  });

  final String label;
  final Color color;
  final String codeLabel;

  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween<double>(begin: 0.35, end: 1).animate(
              CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
            ),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: widget.color,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
          ),
          if (widget.codeLabel.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Text(
                  widget.codeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.link,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Painter del mapa offline ─────────────────────────────────────────

/// Pinta el mapa sin conexión: retícula, polilínea de la ruta (tramo
/// recorrido sólido + restante punteado), paradas, pines de origen y
/// destino, bus rotado según rumbo con anillos pulsantes y pill de
/// velocidad, y el marcador GPS del usuario con círculo de precisión.
class _RouteMapPainter extends CustomPainter {
  _RouteMapPainter({
    required this.centerKm,
    required this.scale,
    required this.size,
    required this.route,
    required this.routeKm,
    required this.busKm,
    required this.busKmPos,
    required this.busHeadingRad,
    required this.busSpeedKmh,
    required this.userKm,
    required this.userAccuracyKm,
    required this.pulse,
  });

  final Offset centerKm;
  final double scale;
  final Size size;
  final TrackingRouteModel? route;
  final List<Offset> routeKm;
  final double busKm;
  final Offset? busKmPos;
  final double busHeadingRad;
  final double? busSpeedKmh;
  final Offset? userKm;
  final double userAccuracyKm;
  final double pulse;

  Offset _screenOf(Offset km) => Offset(
        size.width / 2 + (km.dx - centerKm.dx) * scale,
        size.height / 2 - (km.dy - centerKm.dy) * scale,
      );

  @override
  void paint(Canvas canvas, Size canvasSize) {
    // Fondo del mapa.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = AppColors.surfaceHeader,
    );
    _drawGrid(canvas);

    if (routeKm.length >= 2) {
      _drawRoute(canvas);
      _drawStops(canvas);
    }

    _drawUser(canvas);
    _drawBus(canvas);

    if (routeKm.isEmpty && busKmPos == null && userKm == null) {
      _drawHint(canvas, 'Esperando señal GPS…');
    } else if (routeKm.isEmpty) {
      _drawHint(canvas, 'Ruta no disponible en el catálogo offline',
          yFactor: 0.66);
    }
  }

  // ── Retícula (look de mapa sin tiles) ─────────────────────────────

  void _drawGrid(Canvas canvas) {
    const steps = [200.0, 100.0, 50.0, 20.0, 10.0, 5.0, 2.0, 1.0, 0.5];
    var step = steps.last;
    for (final s in steps) {
      if (s * scale >= 64) {
        step = s;
        break;
      }
    }

    final paint = Paint()
      ..color = AppColors.outline.withOpacity(0.38)
      ..strokeWidth = 0.5;

    final halfWkm = size.width / 2 / scale;
    final halfHkm = size.height / 2 / scale;
    final startX = ((centerKm.dx - halfWkm) / step).floor() * step;
    final endX = ((centerKm.dx + halfWkm) / step).ceil() * step;
    for (var x = startX; x <= endX; x += step) {
      final px = _screenOf(Offset(x, centerKm.dy)).dx;
      canvas.drawLine(
        Offset(px, 0),
        Offset(px, size.height),
        paint,
      );
    }
    final startY = ((centerKm.dy - halfHkm) / step).floor() * step;
    final endY = ((centerKm.dy + halfHkm) / step).ceil() * step;
    for (var y = startY; y <= endY; y += step) {
      final py = _screenOf(Offset(centerKm.dx, y)).dy;
      canvas.drawLine(
        Offset(0, py),
        Offset(size.width, py),
        paint,
      );
    }
  }

  // ── Polilínea de la ruta ──────────────────────────────────────────

  void _drawRoute(Canvas canvas) {
    final cum = route!.cumulativeKm;
    final total = cum.last;

    // Punto exacto donde va el bus sobre la polilínea.
    var split = routeKm.first;
    var splitIdx = 0;
    for (var i = 0; i < routeKm.length - 1; i++) {
      if (busKm <= cum[i + 1] || i == routeKm.length - 2) {
        final segKm = cum[i + 1] - cum[i];
        final t = segKm <= 0
            ? 0.0
            : ((busKm - cum[i]) / segKm).clamp(0.0, 1.0).toDouble();
        split = Offset.lerp(routeKm[i], routeKm[i + 1], t)!;
        splitIdx = i;
        break;
      }
    }

    // Tramo recorrido: sólido con brillo.
    if (busKm > 0.01) {
      final firstPx = _screenOf(routeKm.first);
      final done = Path()..moveTo(firstPx.dx, firstPx.dy);
      for (var i = 1; i <= splitIdx; i++) {
        final p = _screenOf(routeKm[i]);
        done.lineTo(p.dx, p.dy);
      }
      done.lineTo(_screenOf(split).dx, _screenOf(split).dy);

      canvas.drawPath(
        done,
        Paint()
          ..color = AppColors.primary.withOpacity(0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        done,
        Paint()
          ..color = AppColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Tramo restante: punteado.
    if (busKm < total - 0.01) {
      final rest = Path();
      var started = busKm <= 0.01;
      if (!started) {
        rest.moveTo(_screenOf(split).dx, _screenOf(split).dy);
      } else {
        rest.moveTo(_screenOf(routeKm.first).dx, _screenOf(routeKm.first).dy);
      }
      for (var i = started ? 1 : splitIdx + 1; i < routeKm.length; i++) {
        final p = _screenOf(routeKm[i]);
        rest.lineTo(p.dx, p.dy);
      }
      _drawDashedPath(
        canvas,
        rest,
        Paint()
          ..color = AppColors.link
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const dash = 10.0;
    const gap = 9.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  // ── Paradas, origen y destino ────────────────────────────────────

  void _drawStops(Canvas canvas) {
    final points = route!.points;
    final cum = route!.cumulativeKm;

    // Índice de la próxima parada del bus.
    var nextIdx = -1;
    for (var i = 0; i < points.length; i++) {
      if (busKm < cum[i]) {
        nextIdx = i;
        break;
      }
    }

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final px = _screenOf(routeKm[i]);
      final passed = i == 0 || busKm >= cum[i] - 0.01;
      final isNext = i == nextIdx;

      switch (p.kind) {
        case RoutePointKind.origin:
          canvas.drawCircle(
            px,
            11,
            Paint()..color = AppColors.link.withOpacity(0.22),
          );
          canvas.drawCircle(
            px,
            6,
            Paint()
              ..color = AppColors.primary
              ..style = PaintingStyle.fill,
          );
          canvas.drawCircle(
            px,
            6,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          break;

        case RoutePointKind.stop:
          canvas.drawCircle(
            px,
            5.5,
            Paint()
              ..color = passed
                  ? AppColors.primary
                  : (isNext ? AppColors.link : AppColors.surfaceInput),
          );
          canvas.drawCircle(
            px,
            5.5,
            Paint()
              ..color = passed
                  ? AppColors.primary
                  : (isNext ? AppColors.link : AppColors.outline)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          if (isNext) {
            canvas.drawCircle(
              px,
              10,
              Paint()
                ..color = AppColors.link.withOpacity(0.25)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5,
            );
          }
          break;

        case RoutePointKind.destination:
          final done = passed;
          final color = done ? AppColors.success : AppColors.primary;
          canvas.drawCircle(
            px,
            12,
            Paint()..color = color.withOpacity(0.24),
          );
          canvas.drawCircle(px, 6.5, Paint()..color = color);
          canvas.drawCircle(
            px,
            6.5,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          break;
      }
    }
  }

  // ── Marcador GPS del usuario ─────────────────────────────────────

  void _drawUser(Canvas canvas) {
    final user = userKm;
    if (user == null) return;
    final px = _screenOf(user);

    // Círculo de precisión del GPS (dato real del receptor).
    if (userAccuracyKm > 0) {
      final r = (userAccuracyKm * scale).clamp(6.0, 160.0).toDouble();
      canvas.drawCircle(
        px,
        r,
        Paint()..color = AppColors.link.withOpacity(0.07),
      );
      canvas.drawCircle(
        px,
        r,
        Paint()
          ..color = AppColors.link.withOpacity(0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    // Anillos pulsantes (dos, desfasados como el diseño de referencia).
    for (final phase in [pulse, (pulse + 0.5) % 1.0]) {
      canvas.drawCircle(
        px,
        8 + phase * 16,
        Paint()..color = AppColors.link.withOpacity((1 - phase) * 0.35),
      );
    }

    // Punto del usuario.
    canvas.drawCircle(px, 6, Paint()..color = AppColors.primary);
    canvas.drawCircle(
      px,
      6,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(px, 2.2, Paint()..color = Colors.white);

    // Etiqueta «TÚ».
    _drawLabelChip(canvas, px + const Offset(10, -26), 'TÚ',
        background: AppColors.link, foreground: AppColors.surface);
  }

  // ── Marcador del bus (rotado según rumbo) ─────────────────────────

  void _drawBus(Canvas canvas) {
    final bus = busKmPos;
    if (bus == null) return;
    final px = _screenOf(bus);

    // Anillos pulsantes alrededor del bus.
    for (final phase in [pulse, (pulse + 0.5) % 1.0]) {
      canvas.drawCircle(
        px,
        13 + phase * 17,
        Paint()..color = AppColors.primary.withOpacity((1 - phase) * 0.30),
      );
    }

    // Cuerpo del bus visto desde arriba, apuntando al norte antes de
    // rotarlo según el rumbo de la ruta.
    canvas.save();
    canvas.translate(px.dx, px.dy);
    canvas.rotate(busHeadingRad);

    // Sombra.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-8 + 1, -17 + 2.2, 16, 34),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0x59000000),
    );

    // Carrocería.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-8, -17, 16, 34),
        const Radius.circular(4),
      ),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-8, -17, 16, 34),
        const Radius.circular(4),
      ),
      Paint()
        ..color = AppColors.primaryHover
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Parabrisas (frente = norte).
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-6, -15, 12, 5),
        const Radius.circular(2),
      ),
      Paint()..color = AppColors.primaryHover,
    );

    // Franjas laterales (ventanas).
    canvas.drawRect(
      const Rect.fromLTWH(-7.2, -8, 2.4, 13),
      Paint()..color = AppColors.primaryHover.withOpacity(0.85),
    );
    canvas.drawRect(
      const Rect.fromLTWH(4.8, -8, 2.4, 13),
      Paint()..color = AppColors.primaryHover.withOpacity(0.85),
    );

    // Techo de cristal.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4.4, -6, 8.8, 10),
        const Radius.circular(1.5),
      ),
      Paint()..color = AppColors.surfaceInput,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4.4, -6, 8.8, 10),
        const Radius.circular(1.5),
      ),
      Paint()
        ..color = AppColors.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6,
    );

    // Faro delantero.
    final Path lamp = Path()
      ..moveTo(-3.5, -17)
      ..lineTo(3.5, -17)
      ..lineTo(0, -20.5)
      ..close();
    canvas.drawPath(
      lamp,
      Paint()..color = AppColors.link.withOpacity(0.35),
    );

    canvas.restore();

    // Pill de velocidad en tiempo real (sin rotación, siempre legible).
    final speed = busSpeedKmh;
    final text = speed == null ? '— km/h' : '${speed.round()} km/h';
    _drawSpeedPill(canvas, px + const Offset(0, -30), text);
  }

  void _drawSpeedPill(Canvas canvas, Offset center, String text) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final w = tp.width + 26;
    const h = 18.0;
    final rect = Rect.fromCenter(center: center, width: w, height: h);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(9));

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = AppColors.surfaceContainer
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    // Punto verde de «en movimiento».
    canvas.drawCircle(
      Offset(rect.left + 10, center.dy),
      2.6,
      Paint()..color = AppColors.success,
    );
    tp.paint(canvas, center - Offset(tp.width / 2 - 6, tp.height / 2));
  }

  void _drawLabelChip(
    Canvas canvas,
    Offset topLeft,
    String text, {
    required Color background,
    required Color foreground,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: foreground,
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final bg = RRect.fromRectAndRadius(
      Rect.fromLTWH(topLeft.dx, topLeft.dy, tp.width + 12, tp.height + 6),
      const Radius.circular(6),
    );
    canvas.drawRRect(bg, Paint()..color = background);
    tp.paint(canvas, topLeft + const Offset(6, 3));
  }

  void _drawHint(Canvas canvas, String message, {double yFactor = 0.5}) {
    final tp = TextPainter(
      text: TextSpan(
        text: message,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.onSurfaceSecondary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 48);

    tp.paint(
      canvas,
      Offset(
        (size.width - tp.width) / 2,
        size.height * yFactor - tp.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(_RouteMapPainter old) =>
      old.pulse != pulse ||
      old.centerKm != centerKm ||
      old.scale != scale ||
      old.busKmPos != busKmPos ||
      old.busKm != busKm ||
      old.userKm != userKm ||
      old.busSpeedKmh != busSpeedKmh ||
      old.busHeadingRad != busHeadingRad ||
      old.route != route ||
      !identical(old.routeKm, routeKm);
}
