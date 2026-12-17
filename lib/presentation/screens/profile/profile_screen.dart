import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/widgets/pedrocarr_logo.dart';
import '../../../routes/app_routes.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../contact/contact_modal.dart';

/// Perfil del usuario: datos de la sesión, preferencias de moneda e
/// idioma, información y ayuda, y cierre de sesión.
///
/// Diseño (mockup Stitch `perfil.html`, tema oscuro):
/// - Header navy (`surface-header`) con dot-grid, botón "volver" (que en
///   esta app vive como pestaña: vuelve al Inicio vía [onGoToTab]), logo
///   PEDROCARR y botón de editar perfil.
/// - Hoja de contenido (`surface-container`) con esquinas superiores
///   redondeadas (24 px) que se superpone al header 24 px hacia arriba
///   (el `-mt-6` del mockup), con borde superior.
/// - Secciones agrupadas: CUENTA y PREFERENCIAS (iconos azul `link`),
///   INFORMACIÓN Y AYUDA y APLICACIÓN (iconos gris `on-surface-secondary`).
/// - Botón de cerrar sesión en `rose-300` y pie con la versión.
///
/// Limpieza incluida en el rediseño: se retiró la fila "Notificaciones"
/// (la campana del Inicio ya abre el historial) junto con ~180 líneas de
/// código muerto que llevaba encima (`_onNotificationSwitch`,
/// `_sendTestNotification`, `_refreshNotifications` y `_notifEnabled`
/// no se usaban en el build). "Destinos" ahora navega de verdad a la
/// pantalla de destinos y "Privacidad" abre los ajustes del sistema.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onGoToTab});

  /// Callback del shell para cambiar de pestaña. La usa el botón "volver"
  /// del header: en el mockup es "Volver al inicio" y aquí el perfil es
  /// una pestaña del [IndexedStack], no una ruta apilada.
  final void Function(int)? onGoToTab;

  /// emerald-300 del mockup (etiqueta "Al día").
  static const Color _kEmerald300 = Color(0xFF6EE7B7);

  /// rose-300 del mockup (cerrar sesión).
  static const Color _kRose300 = Color(0xFFFDA4AF);

  /// Cuánto se superpone la hoja al header (el `-mt-6` = 24 px del mockup).
  static const double _sheetOverlap = 24;

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final appData = context.watch<AppDataProvider>();
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      // La barra de estado toma el navy del header.
      backgroundColor: AppColors.surfaceHeader,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context, auth),
            Expanded(
              child: Stack(
                children: [
                  // Fondo bajo la hoja: tapa la franja que deja libre el
                  // `Transform.translate` (los últimos 24 px del body).
                  const Positioned.fill(
                    child: ColoredBox(color: AppColors.surfaceContainer),
                  ),
                  // Hoja con esquinas redondeadas superpuesta al header.
                  Positioned.fill(
                    child: Transform.translate(
                      offset: const Offset(0, -_sheetOverlap),
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          color: AppColors.surfaceContainer,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(AppRadius.xl),
                          ),
                          border: Border(
                            top: BorderSide(color: AppColors.outline),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(AppRadius.xl),
                          ),
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              20,
                              AppSpacing.lg,
                              AppSpacing.xl + bottomInset,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildAccountSection(context, auth),
                                const SizedBox(height: AppSpacing.lg),
                                _buildPreferencesSection(context, auth),
                                const SizedBox(height: AppSpacing.lg),
                                _buildInfoHelpSection(context, appData),
                                const SizedBox(height: AppSpacing.lg),
                                _buildAppSection(context),
                                if (auth.isLoggedIn) ...[
                                  const SizedBox(height: AppSpacing.lg),
                                  _buildLogoutButton(context),
                                ],
                                const SizedBox(height: AppSpacing.lg),
                                _buildVersionFooter(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────

  Widget _buildHeader(BuildContext context, AuthProvider auth) {
    final user = auth.user;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader,
        border: Border(
          bottom: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      child: CustomPaint(
        painter: _NavyDotGridPainter(),
        child: Padding(
          // px-lg pt-md pb-12 del mockup.
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 48),
          child: Column(
            children: [
              // Top bar: volver, logo, editar.
              Row(
                children: [
                  _buildCircleButton(
                    icon: Icons.arrow_back,
                    onTap: () {
                      if (onGoToTab != null) {
                        onGoToTab!(0);
                      } else {
                        Navigator.pop(context);
                      }
                    },
                  ),
                  const Spacer(),
                  _buildLogo(),
                  const Spacer(),
                  _buildCircleButton(
                    icon: Icons.edit_outlined,
                    onTap: () {
                      // TODO: Navegar a editar perfil
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Editar perfil próximamente')),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Avatar con glow azul (0 0 18px rgba(37,99,235,0.3)).
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surfaceInput,
                  border: Border.all(color: AppColors.primary, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x4D2563EB),
                      blurRadius: 18,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  user?.initials ?? 'U',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                user?.fullName ?? 'Usuario',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user?.email ?? '',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.onSurfaceSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surfaceInput,
      shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 20, color: AppColors.onSurface),
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outline.withOpacity(0.8)),
      ),
      alignment: Alignment.center,
      child: const PedrocarrLogo(size: 34),
    );
  }

  // ── Secciones ─────────────────────────────────────────────────────

  Widget _buildAccountSection(BuildContext context, AuthProvider auth) {
    final user = auth.user;
    return _Section(
      title: 'CUENTA',
      children: [
        _SectionItem(
          icon: Icons.person_outline,
          label: 'Mis datos',
          value: user?.fullName,
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Mis datos próximamente')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.group_outlined,
          label: 'Pasajeros frecuentes',
          badge: '2',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Pasajeros frecuentes próximamente')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.shield_outlined,
          label: 'Cambiar contraseña',
          onTap: () => Navigator.pushNamed(context, Routes.forgotPassword),
        ),
      ],
    );
  }

  Widget _buildPreferencesSection(BuildContext context, AuthProvider auth) {
    return _Section(
      title: 'PREFERENCIAS',
      children: [
        _SectionItem(
          icon: Icons.contrast,
          label: 'Tema',
          value: 'Oscuro',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Tema: solo modo oscuro disponible')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.language,
          label: 'Idioma',
          value: auth.language == 'es' ? 'Español' : 'English',
          onTap: () => _showLanguageSheet(context, auth),
        ),
        _SectionItem(
          icon: Icons.payments_outlined,
          label: 'Moneda',
          value: auth.currency,
          onTap: () => _showCurrencySheet(context, auth),
        ),
      ],
    );
  }

  Widget _buildInfoHelpSection(
      BuildContext context, AppDataProvider appData) {
    // En el mockup los iconos de esta sección van en gris (secondary),
    // no en azul como los de CUENTA/PREFERENCIAS.
    const iconColor = AppColors.onSurfaceSecondary;

    final destinationCount = appData.popularDestinations.length;

    return _Section(
      title: 'INFORMACIÓN Y AYUDA',
      children: [
        _SectionItem(
          icon: Icons.menu_book_outlined,
          iconColor: iconColor,
          label: 'Guía para reservar',
          value: '5 pasos',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Guía próximamente')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.sell_outlined,
          iconColor: iconColor,
          label: 'Tarifas',
          badge: 'EUR',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Tarifas próximamente')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.location_on_outlined,
          iconColor: iconColor,
          label: 'Destinos',
          value: destinationCount == 0
              ? null
              : (destinationCount == 1
                  ? '1 destino'
                  : '$destinationCount destinos'),
          onTap: () => Navigator.pushNamed(context, Routes.destinations),
        ),
        _SectionItem(
          icon: Icons.help_outline,
          iconColor: iconColor,
          label: 'Preguntas frecuentes',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('FAQ próximamente')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.description_outlined,
          iconColor: iconColor,
          label: 'Términos y Condiciones',
          onTap: () => Navigator.pushNamed(context, Routes.terms),
        ),
        _SectionItem(
          icon: Icons.description_outlined,
          iconColor: iconColor,
          label: 'Política de Privacidad',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Política de privacidad próximamente')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.lock_outline,
          iconColor: iconColor,
          label: 'Privacidad',
          value: 'Ajustes de la app',
          onTap: () => PermissionService.instance.openSettings(),
        ),
      ],
    );
  }

  Widget _buildAppSection(BuildContext context) {
    return _Section(
      title: 'APLICACIÓN',
      children: [
        _SectionItem(
          icon: Icons.refresh,
          iconColor: AppColors.onSurfaceSecondary,
          label: 'Actualizaciones de la aplicación',
          value: 'Al día',
          valueColor: _kEmerald300,
          trailing:
              const Icon(Icons.check_circle, size: 16, color: _kEmerald300),
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('PEDROCARR está actualizado')),
            );
          },
        ),
        // Estas dos filas no están en el mockup (su sección APLICACIÓN
        // solo trae "Actualizaciones"), pero el perfil es el único punto
        // de entrada a estas pantallas: se mantienen con el mismo estilo.
        _SectionItem(
          icon: Icons.support_agent,
          iconColor: AppColors.onSurfaceSecondary,
          label: 'Contacto',
          onTap: () => showContactModal(context),
        ),
        _SectionItem(
          icon: Icons.business_outlined,
          iconColor: AppColors.onSurfaceSecondary,
          label: 'Datos de la empresa',
          onTap: () => Navigator.pushNamed(context, Routes.companyData),
        ),
      ],
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: () => _confirmLogout(context),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surfaceInput,
          foregroundColor: _kRose300,
          side: const BorderSide(color: AppColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        ),
        icon: const Icon(Icons.logout, size: 20, color: _kRose300),
        label: const Text(
          'Cerrar sesión',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _kRose300,
          ),
        ),
      ),
    );
  }

  Widget _buildVersionFooter() {
    return Column(
      children: [
        Text(
          'PEDROCARR v${AppConstants.appVersion}',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AppColors.onSurfaceSecondary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          '© 2026 PEDROCARR SRL',
          style: TextStyle(
            fontSize: 11,
            color: AppColors.onSurfaceSecondary,
          ),
        ),
      ],
    );
  }

  // ── Logout ────────────────────────────────────────────────────────

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          title: const Text(
            '¿Cerrar sesión?',
            style: TextStyle(color: AppColors.onSurface),
          ),
          content: const Text(
            'Tendrás que volver a iniciar sesión con tu correo y contraseña.',
            style: TextStyle(color: AppColors.onSurfaceSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Cancelar',
                style: TextStyle(color: AppColors.onSurfaceSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: AppColors.onSurface,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Cerrar sesión'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;
    if (!context.mounted) return;

    await context.read<AuthProvider>().logout();

    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, Routes.login, (_) => false);
  }

  // ── Sheets de preferencias ────────────────────────────────────────

  void _showLanguageSheet(BuildContext context, AuthProvider auth) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => _PreferenceSheet(
        title: 'Idioma',
        options: const [
          _PrefOption(code: 'es', label: 'Español'),
          _PrefOption(code: 'en', label: 'English'),
        ],
        selected: auth.language,
        onSelect: (code) {
          auth.setLanguage(code);
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _showCurrencySheet(BuildContext context, AuthProvider auth) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => _PreferenceSheet(
        title: 'Moneda',
        options: const [
          _PrefOption(code: 'CUP', label: 'CUP — Peso cubano'),
          _PrefOption(code: 'EUR', label: 'EUR — Euro'),
          _PrefOption(code: 'USD', label: 'USD — Dólar estadounidense'),
        ],
        selected: auth.currency,
        onSelect: (code) {
          auth.setCurrency(code);
          Navigator.pop(ctx);
        },
      ),
    );
  }
}

// ── Subwidgets ──────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceInput,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.outline),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Column(
              children: [
                // Divide-y del mockup: separadores a todo el ancho.
                for (int i = 0; i < children.length; i++) ...[
                  children[i],
                  if (i < children.length - 1)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.outline,
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionItem extends StatelessWidget {
  const _SectionItem({
    required this.icon,
    required this.label,
    this.iconColor = AppColors.link,
    this.value,
    this.valueColor,
    this.badge,
    this.trailing,
    this.onTap,
  });

  final IconData icon;

  /// Color del icono de guía. Azul (`link`) en CUENTA y PREFERENCIAS,
  /// gris (`onSurfaceSecondary`) en INFORMACIÓN Y AYUDA y APLICACIÓN,
  /// como en el mockup.
  final Color iconColor;

  final String label;
  final String? value;
  final Color? valueColor;
  final String? badge;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              if (value != null) ...[
                Text(
                  value!,
                  style: TextStyle(
                    fontSize: 11,
                    color: valueColor ?? AppColors.onSurfaceSecondary,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              if (badge != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border:
                        Border.all(color: AppColors.primary.withOpacity(0.4)),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: AppColors.link,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              if (trailing != null)
                trailing!
              else
                const Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: AppColors.onSurfaceSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreferenceSheet extends StatelessWidget {
  const _PreferenceSheet({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final String title;
  final List<_PrefOption> options;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).padding.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.outline,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ...options.map((opt) => _PreferenceOption(
                label: opt.label,
                selected: opt.code == selected,
                onTap: () => onSelect(opt.code),
              )),
        ],
      ),
    );
  }
}

class _PrefOption {
  const _PrefOption({required this.code, required this.label});
  final String code;
  final String label;
}

class _PreferenceOption extends StatelessWidget {
  const _PreferenceOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withOpacity(0.15)
              : AppColors.surfaceInput,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outline,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.link : AppColors.onSurface,
                ),
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, size: 20, color: AppColors.link),
          ],
        ),
      ),
    );
  }
}

class _NavyDotGridPainter extends CustomPainter {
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
