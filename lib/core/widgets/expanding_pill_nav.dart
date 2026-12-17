import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// Bottom nav estilo **Odama Expanding Pill** según el diseño Stitch.
///
/// - 4 pills en una barra horizontal con `justify-between`.
/// - **Activo**: pill expandido (icono + label), `bg primary`, shadow.
/// - **Inactivo**: solo icono, transparente, tap target amplio.
/// - **Badge** en "Mis viajes": dot azul si [badgeCount] > 0.
/// - Transición **260 ms** `cubic-bezier(0.22, 1, 0.36, 1)` (misma del
///   diseño: label expanding, padding, shadow y color de icono).
///
/// Este widget **no** conoce la navegación ni los providers; solo
/// notifica el índice pulsado vía [onItemSelected].
///
/// **Importante:** el widget es *self-contained* en altura — se envuelve
/// en un `Align(heightFactor: 1.0)` para reportar su altura real (≈64 px)
/// aunque el padre le dé constraints loose (como `Scaffold.bottomNavigationBar`,
/// `AppBar.bottom`, `bottomSheet`, etc.). Sin esto, un `Center` externo
/// expandiría el widget a toda la altura disponible y taparía el body.
class ExpandingPillNavBar extends StatelessWidget {
  const ExpandingPillNavBar({
    super.key,
    required this.currentIndex,
    required this.onItemSelected,
    this.badgeCount = 0,
  });

  /// Índice activo: 0 = Inicio, 1 = Buscar, 2 = Mis viajes, 3 = Perfil.
  final int currentIndex;

  /// Se llama al pulsar una pestaña.
  final ValueChanged<int> onItemSelected;

  /// Si > 0 muestra el **dot** azul sobre "Mis viajes". El número no
  /// se muestra (coherente con el diseño HTML: `w-2 h-2` dot + ring).
  final int badgeCount;

  static const List<_NavItem> _items = [
    _NavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
      label: 'Inicio',
    ),
    _NavItem(
      icon: Icons.search,
      activeIcon: Icons.search,
      label: 'Buscar',
    ),
    _NavItem(
      icon: Icons.directions_bus_outlined,
      activeIcon: Icons.directions_bus,
      label: 'Mis viajes',
    ),
    _NavItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: 'Perfil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // `Align` con `heightFactor: 1.0` → `RenderPositionedBox` usa
    // `shrinkWrapHeight = true`, así que reporta la altura real del pill
    // (≈64 px) en vez de expandirse al `maxHeight` disponible.
    //
    // Es la corrección clave: sin esto, cuando `ExpandingPillNavBar` se
    // monta dentro de `Scaffold.bottomNavigationBar` con un `Center`
    // intermedio, el `Center` (heightFactor: null) reporta toda la
    // altura de la pantalla → `Scaffold` cree que el bottom nav mide
    // screenH → el body se queda con 0 px y no se ve nada.
    return Align(
      alignment: Alignment.center,
      heightFactor: 1.0,
      child: ConstrainedBox(
        // HTML: max-w-[358px] centrado horizontalmente.
        constraints: const BoxConstraints(maxWidth: 358),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.surfaceHeader.withOpacity(0.95),
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: AppColors.outline),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.45),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < _items.length; i++)
                _PillItem(
                  item: _items[i],
                  active: i == currentIndex,
                  showBadge: i == 2 && badgeCount > 0,
                  onTap: () => onItemSelected(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Privados ────────────────────────────────────────────────────────────

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class _PillItem extends StatelessWidget {
  const _PillItem({
    required this.item,
    required this.active,
    required this.onTap,
    this.showBadge = false,
  });

  final _NavItem item;
  final bool active;
  final VoidCallback onTap;
  final bool showBadge;

  // Mismo timing que el diseño HTML:
  //   padding/shadow/label: 260 ms cubic-bezier(0.22, 1, 0.36, 1)
  //   color:                180 ms ease
  // Fix H-05: la duración vive una sola vez, en `AppTheme.pillAnimation`
  // (antes aquí 260 ms privados y en el tema 280 ms que nadie usaba).
  static const Duration _pillDuration = AppTheme.pillAnimation;
  static const Duration _colorDuration = Duration(milliseconds: 180);
  static const Curve _pillCurve = Cubic(0.22, 1, 0.36, 1);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.full),
        onTap: onTap,
        child: AnimatedContainer(
          duration: _pillDuration,
          curve: _pillCurve,
          height: 48, // HTML h-12
          padding: EdgeInsets.symmetric(
            horizontal: active ? AppSpacing.lg : AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: active ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.full),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIcon(),
              // Label que aparece/desaparece con AnimatedSize.
              // HTML: max-width 0→96px, opacity 0→1, margin 0→8px.
              AnimatedSize(
                duration: _pillDuration,
                curve: _pillCurve,
                alignment: Alignment.centerLeft,
                child: active
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          item.label,
                          style: const TextStyle(
                            fontSize: 13, // label-lg
                            fontWeight: FontWeight.w600,
                            height: 18 / 13,
                            color: AppColors.onSurface,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIcon() {
    final iconWidget = TweenAnimationBuilder<Color?>(
      tween: ColorTween(
        end: active ? AppColors.onSurface : AppColors.onSurfaceSecondary,
      ),
      duration: _colorDuration,
      builder: (_, color, __) => Icon(
        active ? item.activeIcon : item.icon,
        size: 22,
        color: color ?? AppColors.onSurfaceSecondary,
      ),
    );

    if (!showBadge) return iconWidget;

    // Dot azul (HTML: w-2 h-2 rounded-full bg-link ring-2 ring-surface-header).
    return Stack(
      clipBehavior: Clip.none,
      children: [
        iconWidget,
        Positioned(
          top: -2,
          right: -2,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: AppColors.link,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.surfaceHeader,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
