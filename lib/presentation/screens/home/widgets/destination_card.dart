import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/image_url_builder.dart';
import '../../../../data/models/destination_model.dart';

/// Card individual de destino popular.
///
/// Dimensiones fijas ([width] × [height]) expuestas como constantes
/// para que el carrusel pueda calcular el stride sin hardcodearlas.
class DestinationCard extends StatelessWidget {
  const DestinationCard({
    super.key,
    required this.destination,
    required this.currency,
    required this.onTap,
  });

  static const double width = 172;
  static const double height = 216;

  final DestinationModel destination;
  final String currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.surfaceContainer,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.outline),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(
                imageUrl: ImageUrlBuilder.buildImageUrl(
                  destination.imagePath,
                  width: 400,
                ),
                fit: BoxFit.cover,
                placeholder: (_, __) =>
                    Container(color: AppColors.surfaceInput),
                errorWidget: (_, __, ___) => Container(
                  color: AppColors.surfaceInput,
                  child: const Icon(
                    Icons.image_outlined,
                    color: AppColors.onSurfaceSecondary,
                  ),
                ),
              ),
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHeader.withOpacity(0.75),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.onSurface.withOpacity(0.2),
                    ),
                  ),
                  child: const Icon(
                    Icons.star,
                    size: 16,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.cardSm,
                    AppSpacing.xxl,
                    AppSpacing.cardSm,
                    AppSpacing.cardSm,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        AppColors.surfaceHeader,
                        AppColors.surfaceHeader.withOpacity(0.85),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        destination.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 20 / 15,
                          color: AppColors.onSurface,
                        ),
                      ),
                      if (destination.priceFrom > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Desde ${CurrencyFormatter.formatCompact(destination.priceFrom, currency)}',
                          style: const TextStyle(
                            fontSize: 11,
                            height: 15 / 11,
                            color: AppColors.onSurfaceTertiary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
