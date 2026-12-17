import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import 'primary_button.dart';

/// Vista de error con reintentar. Distingue errores de conexión
/// (sin internet / sin conexión / offline) de errores del servidor.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    this.isConnectionError = false,
    this.title,
  });

  final String message;
  final VoidCallback onRetry;
  final bool isConnectionError;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final effectiveTitle = title ??
        (isConnectionError ? 'Sin conexión' : 'Ha ocurrido un error');
    final icon = isConnectionError ? Icons.wifi_off_outlined : Icons.error_outline;
    final iconColor = isConnectionError ? AppColors.warning : AppColors.danger;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: iconColor),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(effectiveTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.onSurfaceSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'Reintentar',
              icon: Icons.refresh,
              onPressed: onRetry,
              expanded: false,
              height: 44,
            ),
          ],
        ),
      ),
    );
  }
}
