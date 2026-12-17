import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';

/// Onboarding de PEDROCARR: 3 pantallas que se muestran **solo la
/// primera vez** que se abre la aplicación (controlado por la clave
/// `onboarding_seen` en SharedPreferences).
///
/// Cada slide:
/// - **Hero full-bleed** (540 px) con asset local + degradado inferior
///   (176 px) hacia `surfaceHeader`.
/// - **Título** (title-xl) + **descripción** (body-sm) centrados,
///   máx 310 px de ancho.
/// - **Puntos de paso**: activo 24×6, inactivos 8×6 (pill).
/// - **CTA pill full-width**: "Continuar" en los dos primeros,
///   "Empezar ahora" en el último.
///
/// Al completar el último slide se guarda `onboarding_seen = true` y
/// se navega a Login (o Home si ya hay sesión guardada).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const String _prefsKey = 'onboarding_seen';

  final PageController _pageController = PageController();
  int _currentPage = 0;

  /// Los 3 slides del diseño Stitch, con assets locales.
  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      assetPath: 'assets/backgrounds/onboarding1.jpg',
      title: 'Viajar por Cuba nunca fue tan fácil',
      description:
          'Consulta horarios en tiempo real, elige las mejores rutas y '
          'paga tus boletos directo desde la app de PEDROCARR.',
      ctaLabel: 'Continuar',
    ),
    _OnboardingSlide(
      assetPath: 'assets/backgrounds/onboarding2.jpg',
      title: 'Tus pasajeros siempre listos',
      description:
          'Guarda acompañantes frecuentes y escanea el QR de tu Carnet '
          'de Identidad para completar tus datos en segundos.',
      ctaLabel: 'Continuar',
    ),
    _OnboardingSlide(
      assetPath: 'assets/backgrounds/onboarding3.jpg',
      title: 'Aborda directo con tu pase QR',
      description: 'Lleva tu boleto digital en el teléfono, añade equipaje '
          'adicional y gestiona tus reservas sin hacer filas.',
      ctaLabel: 'Empezar ahora',
    ),
  ];

  // ── Ciclo de vida ──────────────────────────────────────────────────

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // ── Acciones ───────────────────────────────────────────────────────

  Future<void> _onNext() async {
    if (_currentPage < _slides.length - 1) {
      await _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      await _complete();
    }
  }

  Future<void> _complete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, true);

    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    Navigator.of(context).pushReplacementNamed(
      auth.isLoggedIn ? Routes.home : Routes.login,
    );
  }

  // ── Build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Bloquea el botón atrás durante el onboarding.
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.surfaceHeader,
        body: SafeArea(
          bottom: false,
          child: PageView(
            controller: _pageController,
            onPageChanged: (idx) => setState(() => _currentPage = idx),
            children: [
              for (var i = 0; i < _slides.length; i++)
                _buildSlide(_slides[i], i),
            ],
          ),
        ),
      ),
    );
  }

  // ── Slide ──────────────────────────────────────────────────────────

  Widget _buildSlide(_OnboardingSlide slide, int index) {
    return Column(
      children: [
        // ── Hero full-bleed 540 px ────────────────────────────────
        SizedBox(
          height: 540,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  slide.assetPath,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (_, __, ___) => Container(
                    color: AppColors.surfaceHeader,
                  ),
                ),
              ),
              // Degradado inferior 176 px (h-44) hacia surfaceHeader.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 176,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.surfaceHeader.withOpacity(0.0),
                          AppColors.surfaceHeader.withOpacity(0.8),
                          AppColors.surfaceHeader,
                        ],
                        stops: const [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // ── Contenido: título + desc + dots + CTA ─────────────────
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(
              left: 24,
              right: 24,
              bottom: 32,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 310),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        slide.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 28 / 22,
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        slide.description,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          height: 15 / 11,
                          color: AppColors.onSurfaceSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _buildDots(index),
                const SizedBox(height: 12),
                _buildCta(slide.ctaLabel),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDots(int activeIndex) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < _slides.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.ease,
              width: i == activeIndex ? 24 : 8,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: i == activeIndex ? AppColors.primary : AppColors.outline,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCta(String label) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: _onNext,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onSurface,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            height: 18 / 13,
            color: AppColors.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Modelo interno de un slide del onboarding.
class _OnboardingSlide {
  final String assetPath;
  final String title;
  final String description;
  final String ctaLabel;

  const _OnboardingSlide({
    required this.assetPath,
    required this.title,
    required this.description,
    required this.ctaLabel,
  });
}
