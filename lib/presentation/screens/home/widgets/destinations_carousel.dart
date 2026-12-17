import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/widgets/loading_shimmer.dart';
import '../../../../data/models/destination_model.dart';
import 'destination_card.dart';

/// Carrusel horizontal de "Destinos populares".
///
/// Gestiona internamente el scroll, el índice activo (dots) y los
/// botones de flecha. Delega el render de cada card a [DestinationCard].
/// Muestra shimmer mientras carga y `SizedBox.shrink()` si no hay datos.
class DestinationsCarousel extends StatefulWidget {
  const DestinationsCarousel({
    super.key,
    required this.destinations,
    required this.isLoading,
    required this.currency,
    required this.onDestinationTap,
    required this.onViewAll,
  });

  final List<DestinationModel> destinations;
  final bool isLoading;
  final String currency;
  final ValueChanged<DestinationModel> onDestinationTap;
  final VoidCallback onViewAll;

  @override
  State<DestinationsCarousel> createState() => _DestinationsCarouselState();
}

class _DestinationsCarouselState extends State<DestinationsCarousel> {
  static const double _cardWidth = DestinationCard.width;
  static const double _cardHeight = DestinationCard.height;
  static const double _cardStride = _cardWidth + AppSpacing.md;

  final ScrollController _scrollController = ScrollController();
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_syncIndex);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_syncIndex)
      ..dispose();
    super.dispose();
  }

  void _syncIndex() {
    if (!_scrollController.hasClients) return;
    final count = widget.destinations.length;
    if (count == 0) return;
    final index = (_scrollController.offset / _cardStride)
        .round()
        .clamp(0, count - 1)
        .toInt();
    if (index != _currentIndex) {
      setState(() => _currentIndex = index);
    }
  }

  void _goToIndex(int index) {
    final count = widget.destinations.length;
    if (count == 0 || !_scrollController.hasClients) return;
    final target = index.clamp(0, count - 1).toInt();
    _scrollController.animateTo(
      target * _cardStride,
      duration: const Duration(milliseconds: 280),
      curve: AppTheme.pillCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading && widget.destinations.isEmpty) {
      return LoadingShimmer.list(count: 1, height: _cardHeight);
    }
    if (widget.destinations.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Destinos populares',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  height: 24 / 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _RoundArrowButton(
              icon: Icons.chevron_left,
              onTap: _currentIndex > 0
                  ? () => _goToIndex(_currentIndex - 1)
                  : null,
            ),
            const SizedBox(width: AppSpacing.xs),
            _RoundArrowButton(
              icon: Icons.chevron_right,
              onTap: _currentIndex < widget.destinations.length - 1
                  ? () => _goToIndex(_currentIndex + 1)
                  : null,
            ),
            const SizedBox(width: AppSpacing.sm),
            GestureDetector(
              onTap: widget.onViewAll,
              child: const Text(
                'Ver todos',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.link,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: _cardHeight,
          child: ListView.separated(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            itemCount: widget.destinations.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) => DestinationCard(
              destination: widget.destinations[index],
              currency: widget.currency,
              onTap: () => widget.onDestinationTap(widget.destinations[index]),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.destinations.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: i == _currentIndex ? 20 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _currentIndex
                      ? AppColors.primary
                      : AppColors.outline,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RoundArrowButton extends StatelessWidget {
  const _RoundArrowButton({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: AppColors.surfaceInput,
      shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            icon,
            size: 18,
            color: enabled
                ? AppColors.onSurfaceSecondary
                : AppColors.onSurfaceSecondary.withOpacity(0.4),
          ),
        ),
      ),
    );
  }
}
