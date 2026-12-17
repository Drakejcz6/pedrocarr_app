import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/notifications/local_notifications_service.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../data/models/app_notification_model.dart';
import '../../../routes/app_routes.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../contact/contact_modal.dart';

/// Perfil del usuario: datos de la sesión, preferencias de moneda e
/// idioma, notificaciones locales, historial de avisos y cierre de sesión.
///
/// Alineado 100% con el diseño Stitch: header navy con dot-grid, avatar
/// circular, secciones agrupadas (CUENTA, PREFERENCIAS, INFORMACIÓN Y AYUDA,
/// APLICACIÓN) y botón de cerrar sesión destacado.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _notifEnabled = false;

  @override
  void initState() {
    super.initState();
    PermissionService.instance.notificationsGranted.then((granted) {
      if (mounted) {
        setState(() => _notifEnabled = granted);
      }
    });
  }

  Future<void> _onNotificationSwitch(bool value) async {
    if (value) {
      final granted =
          await LocalNotificationsService.instance.requestPermissions();
      if (!mounted) return;
      setState(() => _notifEnabled = granted);
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo activar el permiso de notificaciones.'),
          ),
        );
      }
    } else {
      setState(() => _notifEnabled = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Gestiona las notificaciones en los ajustes del sistema.'),
        ),
      );
      await PermissionService.instance.openSettings();
    }
  }

  Future<void> _sendTestNotification() async {
    try {
      await context.read<AppDataProvider>().sendTestNotification();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e))),
      );
      return;
    }
    final granted = await PermissionService.instance.notificationsGranted;
    if (!mounted) return;
    setState(() => _notifEnabled = granted);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notificación enviada')),
    );
  }

  Future<void> _refreshNotifications() async {
    await context.read<AppDataProvider>().loadNotifications();
  }

  IconData _iconFor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.confirmation:
        return Icons.confirmation_num_outlined;
      case AppNotificationType.reminder:
        return Icons.alarm_outlined;
      case AppNotificationType.general:
        return Icons.info_outline;
    }
  }

  Future<void> _openNotificationsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Consumer<AppDataProvider>(
              builder: (sheetViewContext, appData, child) {
                final notifications = appData.notifications;
                return Column(
                  mainAxisSize: MainAxisSize.min,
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
                    Text(
                      'Historial de notificaciones',
                      style: Theme.of(sheetViewContext).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Flexible(
                      child: notifications.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.xl,
                              ),
                              child: Text(
                                'No tienes notificaciones aún',
                                textAlign: TextAlign.center,
                                style: Theme.of(sheetViewContext)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: AppColors.onSurfaceSecondary,
                                    ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: notifications.length,
                              separatorBuilder: (_, __) => const Divider(),
                              itemBuilder: (itemContext, index) {
                                final notification = notifications[index];
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.md,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        _iconFor(notification.type),
                                        size: 20,
                                        color: AppColors.link,
                                      ),
                                      const SizedBox(width: AppSpacing.md),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              notification.title,
                                              style: Theme.of(itemContext)
                                                  .textTheme
                                                  .titleSmall,
                                            ),
                                            const SizedBox(
                                              height: AppSpacing.xs,
                                            ),
                                            Text(
                                              notification.body,
                                              style: Theme.of(itemContext)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                            const SizedBox(
                                              height: AppSpacing.xs,
                                            ),
                                            Text(
                                              DateFormatter.dateTime(
                                                notification.createdAt,
                                              ),
                                              style: Theme.of(itemContext)
                                                  .textTheme
                                                  .labelSmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                    if (notifications.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      TextButton.icon(
                        onPressed: () async {
                          await appData.clearNotifications();
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        },
                        icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                        label: const Text('Borrar historial'),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmLogout() async {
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

    if (!mounted) return;
    if (confirmed != true) return;

    await context.read<AuthProvider>().logout();

    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, Routes.login, (_) => false);
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final appData = context.watch<AppDataProvider>();

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(auth),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildAccountSection(auth),
                    const SizedBox(height: AppSpacing.xl),
                    _buildPreferencesSection(auth),
                    const SizedBox(height: AppSpacing.xl),
                    _buildInfoHelpSection(),
                    const SizedBox(height: AppSpacing.xl),
                    _buildAppSection(appData),
                    if (auth.isLoggedIn) ...[
                      const SizedBox(height: AppSpacing.xl),
                      _buildLogoutButton(),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    _buildVersionFooter(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────

  Widget _buildHeader(AuthProvider auth) {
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            children: [
              // Top bar: back, logo, edit
              Row(
                children: [
                  _buildCircleButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.pop(context),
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
              // Avatar
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surfaceInput,
                  border: Border.all(color: AppColors.primary, width: 2),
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
              // Nombre
              Text(
                user?.fullName ?? 'Usuario',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              // Email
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
      child: const Icon(Icons.directions_bus, size: 26, color: Colors.white),
    );
  }

  // ── Secciones ─────────────────────────────────────────────────────

  Widget _buildAccountSection(AuthProvider auth) {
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

  Widget _buildPreferencesSection(AuthProvider auth) {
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
          onTap: () => _showLanguageSheet(auth),
        ),
        _SectionItem(
          icon: Icons.payments_outlined,
          label: 'Moneda',
          value: auth.currency,
          onTap: () => _showCurrencySheet(auth),
        ),
      ],
    );
  }

  Widget _buildInfoHelpSection() {
    return _Section(
      title: 'INFORMACIÓN Y AYUDA',
      children: [
        _SectionItem(
          icon: Icons.menu_book_outlined,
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
          label: 'Destinos',
          value: '13 ciudades',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Destinos próximamente')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.help_outline,
          label: 'Preguntas frecuentes',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('FAQ próximamente')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.description_outlined,
          label: 'Términos y Condiciones',
          onTap: () => Navigator.pushNamed(context, Routes.terms),
        ),
        _SectionItem(
          icon: Icons.description_outlined,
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
          label: 'Privacidad',
          value: 'Ajustes de la app',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Ajustes de privacidad próximamente')),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAppSection(AppDataProvider appData) {
    return _Section(
      title: 'APLICACIÓN',
      children: [
        _SectionItem(
          icon: Icons.notifications_outlined,
          label: 'Notificaciones',
          value: '${appData.notifications.length}',
          onTap: _openNotificationsSheet,
        ),
        _SectionItem(
          icon: Icons.refresh,
          label: 'Actualizaciones',
          value: 'Al día',
          valueColor: const Color(0xFF6EE7B7),
          trailing: const Icon(
            Icons.check_circle,
            size: 16,
            color: Color(0xFF6EE7B7),
          ),
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('PEDROCARR está actualizado')),
            );
          },
        ),
        _SectionItem(
          icon: Icons.support_agent,
          label: 'Contacto',
          onTap: () => showContactModal(context),
        ),
        _SectionItem(
          icon: Icons.business_outlined,
          label: 'Datos de la empresa',
          onTap: () => Navigator.pushNamed(context, Routes.companyData),
        ),
      ],
    );
  }

  Widget _buildLogoutButton() {
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _confirmLogout,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surfaceInput,
          foregroundColor: const Color(0xFFFCA5A5),
          side: const BorderSide(color: AppColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        ),
        icon: const Icon(Icons.logout, size: 20, color: Color(0xFFFCA5A5)),
        label: const Text(
          'Cerrar sesión',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFFFCA5A5),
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

  // ── Sheets de preferencias ────────────────────────────────────────

  void _showLanguageSheet(AuthProvider auth) {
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

  void _showCurrencySheet(AuthProvider auth) {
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
          child: Column(
            children: [
              for (int i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1)
                  Divider(
                    height: 1,
                    color: AppColors.outline,
                    indent: 56,
                  ),
              ],
            ],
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
    this.value,
    this.valueColor,
    this.badge,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.link),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurface,
                ),
              ),
            ),
            if (value != null)
              Text(
                value!,
                style: TextStyle(
                  fontSize: 11,
                  color: valueColor ?? AppColors.onSurfaceSecondary,
                ),
              ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(color: AppColors.primary.withOpacity(0.4)),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.link,
                  ),
                ),
              ),
            if (trailing != null) trailing!,
            if (value != null || badge != null || trailing == null)
              const SizedBox(width: 8),
            if (trailing == null)
              const Icon(
                Icons.chevron_right,
                size: 16,
                color: AppColors.onSurfaceSecondary,
              ),
          ],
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
