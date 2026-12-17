import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/error_view.dart';
import '../../../data/models/app_notification_model.dart';
import '../../../data/models/destination_model.dart';
import '../../../routes/app_routes.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/reservation_provider.dart';
import '../../providers/search_provider.dart';
import 'home_search_card.dart';
import 'widgets/destinations_carousel.dart';
import 'widgets/home_header.dart';
import 'widgets/next_trip_card.dart';
import 'widgets/notifications_sheet.dart';

/// Inicio según el diseño Stitch.
///
/// Este widget es solo el **orquestador**: compone los subwidgets
/// extraídos en [widgets/] y coordina el estado transversal (lectura
/// de notificaciones, medición del header para el overlap del search
/// card, navegación entre tabs).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onGoToTab});

  /// Cambia la pestaña activa del shell:
  /// 0 = Inicio, 1 = Buscar, 2 = Mis viajes, 3 = Perfil.
  final void Function(int tabIndex)? onGoToTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey _headerKey = GlobalKey();

  /// Estado de "leído" por notificación (clave: título + timestamp).
  /// Vive aquí para que el badge del header se actualice en tiempo real
  /// cuando el usuario marca notificaciones desde el modal.
  final Set<String> _readNotificationKeys = {};

  /// Altura del header hasta la primera medición real. Se reemplaza por
  /// la medida real en `_measureHeader` tras el primer layout.
  static const double _kHeaderFallback = 218.0;

  /// Cuánto solapa la search card sobre el borde inferior del header.
  static const double _kHeaderOverlap = 72.0;

  /// Margen extra del spinner del RefreshIndicator para que aparezca
  /// debajo del header (y no superpuesto con él).
  static const double _kRefreshSpinnerMargin = 8.0;

  /// Altura medida del header (se actualiza tras el primer layout y cada
  /// vez que cambian dependencias que puedan afectar su altura, como el
  /// idioma o el nombre del usuario).
  double _headerHeight = _kHeaderFallback;

  /// Flag para evitar medir dos veces en el primer frame (initState +
  /// didChangeDependencies corren ambos en el primer build).
  bool _didInitialMeasure = false;

  // ── Ciclo de vida ──────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _didInitialMeasure = true;
      _measureHeader();
      _bootstrapHome();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Re-mide cuando cambian dependencias (auth.language, auth.user)
    // que pueden alterar la altura real del header. En el primer build
    // `_didInitialMeasure` aún es false → se salta (lo hace initState).
    if (!_didInitialMeasure) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureHeader());
  }

  /// Fetch inicial de Home. Evita duplicar el `bootstrap()` del Splash:
  /// solo refresca si aún no hay datos en memoria.
  void _bootstrapHome() {
    final appData = context.read<AppDataProvider>();
    if (appData.banners.isEmpty && appData.popularDestinations.isEmpty) {
      appData.refreshHome();
    }
    final search = context.read<SearchProvider>();
    if (search.origins.isEmpty && !search.isLoadingCatalogs) {
      search.loadCatalogs();
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────

  void _measureHeader() {
    final context = _headerKey.currentContext;
    if (context == null) return;
    final object = context.findRenderObject();
    if (object is RenderBox && object.hasSize) {
      final height = object.size.height;
      if ((height - _headerHeight).abs() > 0.5 && mounted) {
        setState(() => _headerHeight = height);
      }
    }
  }

  String _notifKey(AppNotificationModel n) =>
      '${n.title}_${n.createdAt.millisecondsSinceEpoch}';

  bool _isRead(AppNotificationModel n) =>
      _readNotificationKeys.contains(_notifKey(n));

  int _unreadCount(List<AppNotificationModel> list) =>
      list.where((n) => !_isRead(n)).length;

  // ── Acciones ───────────────────────────────────────────────────────

  Future<void> _openNotificationsSheet() {
    final appData = context.read<AppDataProvider>();
    return showNotificationsSheet(
      context: context,
      appData: appData,
      isRead: _isRead,
      onMarkRead: (n) {
        setState(() => _readNotificationKeys.add(_notifKey(n)));
      },
      onMarkAllRead: () {
        setState(() {
          for (final n in appData.notifications) {
            _readNotificationKeys.add(_notifKey(n));
          }
        });
      },
    );
  }

  void _selectDestination(DestinationModel destination) {
    final provider = context.read<SearchProvider>();
    DestinationModel? match;
    for (final d in provider.destinations) {
      if (d.id == destination.id) {
        match = d;
        break;
      }
    }
    provider.setDestination(match ?? destination);
    showAppToast(context, 'Destino seleccionado: ${destination.name}');
    widget.onGoToTab?.call(1);
  }

  void _onLanguageChanged(String code, AuthProvider auth) {
    auth.setLanguage(code);
    showAppToast(
      context,
      code == 'es' ? 'Idioma: Español' : 'Language: English',
    );
  }

  // ── Build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final appData = context.watch<AppDataProvider>();
    final auth = context.watch<AuthProvider>();
    final reservations = context.watch<ReservationProvider>();

    final hasFatalError = appData.homeError.isNotEmpty &&
        appData.banners.isEmpty &&
        appData.popularDestinations.isEmpty;

    if (hasFatalError) {
      return ErrorView(
        message: appData.homeError,
        onRetry: () => context.read<AppDataProvider>().refreshHome(),
      );
    }

    // Altura de la zona de solape: search card empieza aquí (en coordenadas
    // de pantalla). clamp defensivo por si el header fuese más bajo que
    // `_kHeaderOverlap` (no debería pasar con el diseño actual).
    final topPadding =
        (_headerHeight - _kHeaderOverlap).clamp(0.0, _headerHeight);

    // Spinner del RefreshIndicator: aparece a `displacement` del top del
    // RefreshIndicator (que está en `topPadding`). Con
    // `_kHeaderOverlap + margin` queda justo debajo del header.
    final displacement = _kHeaderOverlap + _kRefreshSpinnerMargin;

    final firstName = auth.user?.fullName.split(' ').first.trim() ?? '';
    final who = firstName.isNotEmpty ? firstName : 'viajero';
    final upcoming = reservations.upcomingReservations;
    final unread = _unreadCount(appData.notifications);

    // Layering corregido:
    //   1. Header (detrás) → su zona superior (0..topPadding) queda
    //      completamente interactiva porque el scroll no la cubre.
    //   2. Scroll (encima), empieza en `topPadding` → la search card se
    //      dibuja sobre el borde inferior del header (overlap visual
    //      correcto) y los taps en la search card llegan a ella.
    //
    // El banner offline vive en `HomeShell` (compacto, compartido por
    // todas las tabs). Se eliminó el duplicado de aquí para evitar
    // dos fuentes de verdad para "online".
    return Stack(
      children: [
        // 1) Header (dibujado primero = detrás).
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: HomeHeader(
            key: _headerKey,
            userFirstName: who,
            languageCode: auth.language,
            unreadCount: unread,
            onLanguageChanged: (code) => _onLanguageChanged(code, auth),
            onOpenNotifications: _openNotificationsSheet,
          ),
        ),
        // 2) Scroll (dibujado segundo = encima), empieza en `topPadding`.
        Positioned(
          top: topPadding,
          left: 0,
          right: 0,
          bottom: 0,
          child: RefreshIndicator(
            color: AppColors.primary,
            displacement: displacement,
            onRefresh: () => context.read<AppDataProvider>().refreshHome(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              // Sin padding superior: el `Positioned(top: topPadding)` ya
              // posiciona la search card en el sitio correcto.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                108,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HomeSearchCard(),
                  const SizedBox(height: AppSpacing.xl),
                  if (upcoming.isNotEmpty)
                    NextTripCard(
                      reservation: upcoming.first,
                      onViewDetail: (id) => Navigator.pushNamed(
                        context,
                        Routes.reservationDetail,
                        arguments: id,
                      ),
                    ),
                  if (upcoming.isNotEmpty)
                    const SizedBox(height: AppSpacing.xl),
                  DestinationsCarousel(
                    destinations: appData.popularDestinations,
                    isLoading: appData.isLoadingHome,
                    currency: auth.currency,
                    onDestinationTap: _selectDestination,
                    onViewAll: () => Navigator.pushNamed(
                      context,
                      Routes.destinations,
                      arguments: widget.onGoToTab,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
