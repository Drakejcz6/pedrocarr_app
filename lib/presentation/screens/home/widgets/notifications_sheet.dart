import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../data/models/app_notification_model.dart';
import '../../../providers/app_data_provider.dart';

/// Abre el modal de notificaciones con filtros (Todas / Sin leer / Viajes).
///
/// Encapsula el `showModalBottomSheet`, la altura (70 % de pantalla) y
/// el scaffold del sheet. Uso:
///
/// ```dart
/// showNotificationsSheet(
///   context: context,
///   appData: appData,
///   isRead: (n) => ...,
///   onMarkRead: (n) { ... },
///   onMarkAllRead: () { ... },
/// );
/// ```
Future<void> showNotificationsSheet({
  required BuildContext context,
  required AppDataProvider appData,
  required bool Function(AppNotificationModel) isRead,
  required void Function(AppNotificationModel) onMarkRead,
  required VoidCallback onMarkAllRead,
}) {
  final sheetHeight = MediaQuery.of(context).size.height * 0.7;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: BoxConstraints(maxHeight: sheetHeight),
    builder: (sheetContext) {
      return SizedBox(
        height: sheetHeight,
        child: NotificationsSheet(
          appData: appData,
          isRead: isRead,
          onMarkRead: onMarkRead,
          onMarkAllRead: onMarkAllRead,
        ),
      );
    },
  );
}

/// Modal de notificaciones: header con contador, botón "Marcar leídas",
/// tres filtros (Todas / Sin leer / Viajes) y lista con items leídos/
/// no leídos. Tap en un item no leído lo marca como leído.
class NotificationsSheet extends StatefulWidget {
  const NotificationsSheet({
    super.key,
    required this.appData,
    required this.isRead,
    required this.onMarkRead,
    required this.onMarkAllRead,
  });

  final AppDataProvider appData;
  final bool Function(AppNotificationModel) isRead;
  final void Function(AppNotificationModel) onMarkRead;
  final VoidCallback onMarkAllRead;

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  /// Filtro activo: 'all' | 'unread' | 'trips'.
  String _filter = 'all';

  List<AppNotificationModel> _applyFilter(List<AppNotificationModel> all) {
    switch (_filter) {
      case 'unread':
        return all.where((n) => !widget.isRead(n)).toList(growable: false);
      case 'trips':
        return all
            .where((n) =>
                n.type == AppNotificationType.confirmation ||
                n.type == AppNotificationType.reminder)
            .toList(growable: false);
      case 'all':
      default:
        return all;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: widget.appData,
          builder: (context, _) {
            final theme = Theme.of(context);
            final all = widget.appData.notifications;
            final unread = all.where((n) => !widget.isRead(n)).length;
            final filtered = _applyFilter(all);

            return Column(
              children: [
                _buildHandle(),
                _buildHeader(theme, unread),
                const SizedBox(height: AppSpacing.md),
                _buildFilters(),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: filtered.isEmpty
                      ? _buildEmptyState()
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.lg,
                          ),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) =>
                              _buildItem(filtered[index], theme),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.outline,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, int unread) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'Notificaciones',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (unread > 0) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(
                        color: AppColors.primary.withOpacity(0.4),
                      ),
                    ),
                    child: Text(
                      '$unread sin leer',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: AppColors.link,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (unread > 0)
            TextButton(
              onPressed: () {
                widget.onMarkAllRead();
                setState(() {});
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                minimumSize: const Size(0, 0),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                backgroundColor: AppColors.surfaceInput,
                foregroundColor: AppColors.link,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  side: const BorderSide(color: AppColors.outline),
                ),
              ),
              child: const Text(
                'Marcar leídas',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: AppColors.link,
                ),
              ),
            ),
          const SizedBox(width: AppSpacing.xs),
          Material(
            color: AppColors.surfaceInput,
            shape: const CircleBorder(
              side: BorderSide(color: AppColors.outline),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.of(context).pop(),
              child: const SizedBox(
                width: 36,
                height: 36,
                child: Icon(
                  Icons.close,
                  size: 18,
                  color: AppColors.onSurfaceSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          _filterChip('all', 'Todas'),
          const SizedBox(width: AppSpacing.xs),
          _filterChip('unread', 'Sin leer'),
          const SizedBox(width: AppSpacing.xs),
          _filterChip('trips', 'Viajes'),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final active = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.surfaceInput,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.outline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            height: 16 / 12,
            color: active ? AppColors.onSurface : AppColors.onSurfaceSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final String title;
    final String message;
    switch (_filter) {
      case 'unread':
        title = 'Sin notificaciones pendientes';
        message = 'Estás al día. Aquí verás las nuevas cuando lleguen.';
        break;
      case 'trips':
        title = 'Sin notificaciones de viajes';
        message = 'Cuando reserves un viaje, verás las confirmaciones aquí.';
        break;
      default:
        title = 'Sin notificaciones';
        message = 'Aquí verás confirmaciones y recordatorios de tus viajes.';
    }
    return EmptyState(
      icon: Icons.notifications_off_outlined,
      title: title,
      message: message,
    );
  }

  Widget _buildItem(AppNotificationModel n, ThemeData theme) {
    final read = widget.isRead(n);
    return Material(
      color: read
          ? AppColors.surfaceContainer
          : AppColors.surfaceContainer.withOpacity(0.95),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () {
          if (!read) {
            widget.onMarkRead(n);
            setState(() {});
          }
        },
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color:
                  read ? AppColors.outline : AppColors.primary.withOpacity(0.5),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _iconColor(n.type).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  _iconData(n.type),
                  size: 18,
                  color: _iconColor(n.type),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight:
                                  read ? FontWeight.w600 : FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!read)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(n.body, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      DateFormatter.dateTime(n.createdAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconData(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.confirmation:
        return Icons.confirmation_num_outlined;
      case AppNotificationType.reminder:
        return Icons.alarm_outlined;
      case AppNotificationType.general:
        return Icons.info_outline;
    }
  }

  Color _iconColor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.confirmation:
        return AppColors.success;
      case AppNotificationType.reminder:
        return AppColors.warning;
      case AppNotificationType.general:
        return AppColors.link;
    }
  }
}
