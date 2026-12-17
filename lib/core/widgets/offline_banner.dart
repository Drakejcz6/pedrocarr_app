import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../utils/date_formatter.dart';

/// Aviso de modo offline: se muestra cuando no hay conexión y los
/// datos provienen de la caché guardada en el móvil.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, this.lastSyncAt, this.compact = false});

  /// Última sincronización exitosa para informar al usuario.
  final DateTime? lastSyncAt;

  /// Variante delgada para incrustarla bajo el AppBar.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final synced = lastSyncAt != null
        ? 'Actualizado: ${DateFormatter.time(lastSyncAt!)}'
        : null;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: compact ? AppSpacing.sm : AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF332711),
        border: Border(bottom: BorderSide(color: Color(0xFF6B4E0E))),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 18, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              synced != null
                  ? 'Sin conexión — mostrando datos guardados ($synced)'
                  : 'Sin conexión — mostrando datos guardados',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: const Color(0xFFFCD34D),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
