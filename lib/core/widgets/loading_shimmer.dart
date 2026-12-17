import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../config/app_theme.dart';

/// Shimmers de carga del sistema de diseño.
class LoadingShimmer {
  LoadingShimmer._();

  static Widget _base(Widget child) {
    return Shimmer.fromColors(
      baseColor: AppColors.surfaceInput,
      highlightColor: const Color(0xFF2F4070),
      period: const Duration(milliseconds: 1200),
      direction: ShimmerDirection.ltr,
      child: child,
    );
  }

  /// Caja genérica con esquinas redondeadas.
  static Widget box({
    double width = double.infinity,
    double height = 96,
    double radius = AppRadius.md,
  }) {
    return _base(
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }

  /// Línea de texto.
  static Widget line({double width = double.infinity, double height = 14}) {
    return _base(
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
    );
  }

  /// Circulo (avatars, iconos).
  static Widget circle({double size = 48}) {
    return _base(Container(width: size, height: size, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)));
  }

  /// Carrusel de banners.
  static Widget banner({double height = 170}) => box(height: height, radius: AppRadius.lg);

  /// Lista de tarjetas (resultados de búsqueda, reservas, etc.).
  static Widget list({int count = 4, double height = 120, double gap = AppSpacing.md}) {
    return Column(
      children: List.generate(
        count,
        (i) => Padding(
          padding: EdgeInsets.only(bottom: i == count - 1 ? 0 : gap),
          child: box(height: height, radius: AppRadius.lg),
        ),
      ),
    );
  }

  /// Grid 2xN (destinos populares).
  static Widget grid({int count = 6, double height = 150}) {
    return Column(
      children: [
        for (var i = 0; i < count; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              children: [
                Expanded(child: box(height: height, radius: AppRadius.lg)),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: box(height: height, radius: AppRadius.lg)),
              ],
            ),
          ),
      ],
    );
  }
}
