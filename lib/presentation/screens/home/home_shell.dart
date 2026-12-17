import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/widgets/expanding_pill_nav.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';
import '../../providers/reservation_provider.dart';
import '../profile/profile_screen.dart';
import '../reservations/my_reservations_screen.dart';
import '../search/search_screen.dart';
import 'home_screen.dart';

/// Contenedor principal con el bottom nav **Odama Expanding Pill**.
///
/// Mantiene las 4 pestañas vivas en un [IndexedStack] y redirige al
/// login si la sesión se cierra (p. ej. por un 401 automático).
///
/// El bottom nav **no** vive en `HomeScreen`: se monta aquí, en el
/// `Scaffold` del shell, para que sea compartido por las 4 tabs.
///
/// El banner offline también vive aquí (compacto) para que sea visible
/// en todas las tabs con una sola fuente de verdad.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  bool _redirected = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Defensivo: si HomeShell se montara antes de que `restoreSession()`
      // termine (p. ej. deep link directo), no disparamos peticiones con
      // token nulo → 401 en cascada.
      final auth = context.read<AuthProvider>();
      if (auth.isLoggedIn) {
        context.read<ReservationProvider>().refreshReservations(silent: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final appIsOnline = context.select<ReservationProvider, bool>(
      (provider) => provider.isOnline,
    );
    final upcoming = context.select<ReservationProvider, int>(
      (provider) => provider.upcomingCount,
    );

    // Guardia: sesión cerrada → login.
    // Retorno temprano con spinner para evitar el "flash" del shell
    // (home vacío) durante el frame previo a la navegación.
    if (!auth.isLoggedIn) {
      if (!_redirected) {
        _redirected = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          // Race condition: si el usuario se logueó entre el build y este
          // callback (p. ej. login inmediato tras logout), cancelamos la
          // navegación a login.
          if (context.read<AuthProvider>().isLoggedIn) return;
          Navigator.of(context)
              .pushNamedAndRemoveUntil(Routes.login, (r) => false);
        });
      }
      return const Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Logged in: reset del flag para permitir futuras redirecciones.
    _redirected = false;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Aviso de modo offline compartido por todas las tabs.
            // Fuente única: `ReservationProvider.isOnline`.
            if (!appIsOnline) const OfflineBanner(compact: true),
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: [
                  HomeScreen(
                    onGoToTab: (i) => setState(() => _currentIndex = i),
                  ),
                  const SearchScreen(),
                  MyReservationsScreen(
                    onGoToTab: (i) => setState(() => _currentIndex = i),
                  ),
                  // onGoToTab: el botón "volver" del perfil regresa al
                  // Inicio (en el mockup es "Volver al inicio"; el perfil
                  // es pestaña, no ruta apilada).
                  ProfileScreen(
                    onGoToTab: (i) => setState(() => _currentIndex = i),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      // ── Bottom nav: separado del HomeScreen ─────────────────────────
      // HTML: fixed bottom-md (12 px). En Flutter usamos
      // `bottomNavigationBar` (reserva espacio) + SafeArea (gesture bar).
      //
      // FIX: antes había un `Center` envolviendo `ExpandingPillNavBar`.
      // `Center` (heightFactor: null) expandía el pill a toda la altura
      // disponible del Scaffold → `bottomNavigationBarHeight = screenH`
      // → el body se quedaba con 0 px y no se veía nada.
      //
      // Ahora `ExpandingPillNavBar` ya se auto-centra horizontalmente
      // con su propio `Align(heightFactor: 1.0)` y reporta su altura
      // real (~64 px) → `Scaffold` calcula bien el espacio del body.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: ExpandingPillNavBar(
            currentIndex: _currentIndex,
            onItemSelected: (i) => setState(() => _currentIndex = i),
            badgeCount: upcoming,
          ),
        ),
      ),
    );
  }
}
