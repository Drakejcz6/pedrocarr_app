import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// Variante de estilo del botón.
enum ButtonVariant {
  /// Fondo sólido `primary` con texto `on-primary`.
  filled,

  /// Fondo transparente con borde `outline` y texto `on-surface`.
  outlined,

  /// Fondo `surface-input` sin borde visible.
  text,
}

/// Botón primario reutilizable alineado con el sistema de diseño Stitch.
///
/// Soporta variantes [ButtonVariant.filled] (default), [ButtonVariant.outlined]
/// y [ButtonVariant.text]. Maneja estados de carga, disabled, expandido y
/// altura personalizable.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.loading = false,
    this.expanded = true,
    this.height = 52,
    this.variant = ButtonVariant.filled,
    this.isLoading = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final bool isLoading;
  final bool expanded;
  final double height;
  final ButtonVariant variant;

  bool get _isLoading => loading || isLoading;
  bool get _isDisabled => onPressed == null || _isLoading;

  @override
  Widget build(BuildContext context) {
    final ButtonStyle style;

    switch (variant) {
      case ButtonVariant.filled:
        style = ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withOpacity(0.5),
          disabledForegroundColor: Colors.white.withOpacity(0.7),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        );
        break;
      case ButtonVariant.outlined:
        style = OutlinedButton.styleFrom(
          backgroundColor: AppColors.surfaceInput,
          foregroundColor: AppColors.onSurface,
          disabledBackgroundColor: AppColors.surfaceInput.withOpacity(0.5),
          disabledForegroundColor: AppColors.onSurfaceSecondary,
          side: const BorderSide(color: AppColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        );
        break;
      case ButtonVariant.text:
        style = TextButton.styleFrom(
          foregroundColor: AppColors.link,
          disabledForegroundColor: AppColors.onSurfaceSecondary,
          padding: const EdgeInsets.symmetric(horizontal: 20),
        );
        break;
    }

    Widget button;

    if (variant == ButtonVariant.outlined) {
      button = OutlinedButton(
        onPressed: _isDisabled ? null : onPressed,
        style: style,
        child: _buildChild(),
      );
    } else if (variant == ButtonVariant.text) {
      button = TextButton(
        onPressed: _isDisabled ? null : onPressed,
        style: style,
        child: _buildChild(),
      );
    } else {
      button = ElevatedButton(
        onPressed: _isDisabled ? null : onPressed,
        style: style,
        child: _buildChild(),
      );
    }

    if (!expanded) {
      return SizedBox(height: height, child: button);
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: button,
    );
  }

  Widget _buildChild() {
    if (_isLoading) {
      return SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(
            variant == ButtonVariant.filled ? Colors.white : AppColors.primary,
          ),
        ),
      );
    }

    if (icon != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Icon(icon, size: 20),
        ],
      );
    }

    return Text(
      label,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
