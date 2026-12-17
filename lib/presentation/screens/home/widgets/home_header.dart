import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/widgets/pedrocarr_wordmark.dart';
import 'language_selector.dart';
import 'notifications_button.dart';

/// Cabecera de la pantalla de Inicio.
///
/// Incluye wordmark PEDROCARR, selector de idioma, campana de
/// notificaciones con contador, saludo dinámico y titular.
///
/// Es **stateless** y recibe primitives + callbacks (no providers) para
/// que sea fácilmente testeable en isolation.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.userFirstName,
    required this.languageCode,
    required this.unreadCount,
    required this.onLanguageChanged,
    required this.onOpenNotifications,
  });

  /// Nombre de pila del usuario o "viajero" como fallback.
  final String userFirstName;

  /// Código ISO del idioma actual ('es' o 'en').
  final String languageCode;

  /// Notificaciones no leídas (se muestra en el badge de la campana).
  final int unreadCount;

  /// Se llama al elegir un idioma distinto.
  final ValueChanged<String> onLanguageChanged;

  /// Se llama al pulsar la campana.
  final VoidCallback onOpenNotifications;

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Buenos días';
    if (hour >= 12 && hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        88, // espacio reservado para el overlap del search card
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader,
        border: Border(
          bottom: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PedrocarrWordmark(height: 36),
              const Spacer(),
              LanguageSelector(
                currentCode: languageCode,
                onChanged: onLanguageChanged,
              ),
              const SizedBox(width: AppSpacing.xs),
              NotificationsButton(
                unreadCount: unreadCount,
                onTap: onOpenNotifications,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            '$_greeting, $userFirstName',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '¿A dónde quieres viajar hoy?',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 28,
              height: 34 / 28,
              letterSpacing: -0.3,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
