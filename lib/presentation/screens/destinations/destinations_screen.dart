import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/image_url_builder.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/loading_shimmer.dart';
import '../../../data/models/destination_model.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/search_provider.dart';

/// Pantalla "Todos los destinos" según el diseño Stitch.
///
/// - Cabecera fija con manejo (drag handle), título, búsqueda y filtro
///   por región (Todos / Occidente / Centro / Oriente).
/// - Carrusel de "Rutas destacadas" con avance automático (3.8s),
///   flechas manuales y puntos.
/// - Rejilla de 2 columnas con todas las provincias filtradas y el
///   contador de resultados.
///
/// Al seleccionar un destino se fija en el formulario de búsqueda y se
/// vuelve a la pestaña Buscar.
class DestinationsScreen extends StatefulWidget {
  const DestinationsScreen({super.key, this.onGoToTab});

  /// Callback para cambiar de pestaña en el shell (1 = Buscar).
  final void Function(int tabIndex)? onGoToTab;

  @override
  State<DestinationsScreen> createState() => _DestinationsScreenState();
}

class _DestinationsScreenState extends State<DestinationsScreen> {
  static const double _featCardWidth = 300;
  static const double _featCardHeight = 180;
  static const double _featStride = _featCardWidth + AppSpacing.md;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _featScroll = ScrollController();

  String _region = 'all';
  int _featIndex = 0;
  Timer? _featTimer;
  bool _featPaused = false;

  // Regiones de Cuba por nombre de destino/provincia.
  static const Map<String, List<String>> _regionKeywords = {
    'occidente': [
      'habana',
      'varadero',
      'matanzas',
      'pinar',
      'artemisa',
      'mayabeque',
      'isla de la juventud',
    ],
    'centro': [
      'villa clara',
      'santa clara',
      'cienfuegos',
      'sancti',
      'trinidad',
      'ciego',
      'camag',
    ],
    'oriente': [
      'santiago',
      'holgu',
      'guant',
      'granma',
      'bayamo',
      'tunas',
    ],
  };

  static String _regionOf(DestinationModel destination) {
    final haystack =
        '${destination.name} ${destination.description}'.toLowerCase();
    for (final entry in _regionKeywords.entries) {
      for (final keyword in entry.value) {
        if (haystack.contains(keyword)) return entry.key;
      }
    }
    return 'centro';
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _featScroll.addListener(_syncFeatIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AppDataProvider>().refreshHome();
      _startFeatTimer();
    });
  }

  @override
  void dispose() {
    _featTimer?.cancel();
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    _featScroll
      ..removeListener(_syncFeatIndex)
      ..dispose();
    super.dispose();
  }

  // ── Filtros ──────────────────────────────────────────────────────────

  void _onSearchChanged() => setState(() {});

  String get _query => _searchController.text.trim().toLowerCase();

  List<DestinationModel> _filtered(List<DestinationModel> destinations) {
    final q = _query;
    return destinations.where((destination) {
      final matchesRegion =
          _region == 'all' || _regionOf(destination) == _region;
      if (!matchesRegion) return false;
      if (q.isEmpty) return true;
      return destination.name.toLowerCase().contains(q) ||
          destination.description.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  // ── Carrusel destacado ───────────────────────────────────────────────

  void _syncFeatIndex() {
    if (!_featScroll.hasClients) return;
    final count = _featured.length;
    if (count == 0) return;
    final index = (_featScroll.offset / _featStride)
        .round()
        .clamp(0, count - 1)
        .toInt();
    if (index != _featIndex) {
      setState(() => _featIndex = index);
    }
  }

  List<DestinationModel> get _featured {
    final destinations =
        context.read<AppDataProvider>().popularDestinations;
    return destinations.take(3).toList(growable: false);
  }

  void _startFeatTimer() {
    _featTimer?.cancel();
    if (_featPaused || _featured.length < 2) return;
    _featTimer = Timer.periodic(const Duration(milliseconds: 3800), (_) {
      _advanceFeat(1);
    });
  }

  void _pauseFeatTimer() {
    _featTimer?.cancel();
    _featTimer = null;
    _featPaused = true;
  }

  void _resumeFeatTimer() {
    _featPaused = false;
    _startFeatTimer();
  }

  void _advanceFeat(int delta) {
    if (!_featScroll.hasClients) return;
    final count = _featured.length;
    if (count == 0) return;
    // Módulo con envoltura: retroceder desde la primera va a la última.
    final raw = (_featIndex + delta) % count;
    final target = raw < 0 ? raw + count : raw;
    _featScroll.animateTo(
      target * _featStride,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  // ── Selección ────────────────────────────────────────────────────────

  void _selectDestination(DestinationModel destination) {
    final provider = context.read<SearchProvider>();
    DestinationModel? match;
    for (final d in provider.destinations) {
      if (d.id == destination.id) {
        match = d;
        break;
      }
    }
    provider.setDestination(match ?? destination);
    showAppToast(context, 'Destino seleccionado: ${destination.name}');
    widget.onGoToTab?.call(1);
    Navigator.of(context).maybePop();
  }

  // ── Construcción ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final appData = context.watch<AppDataProvider>();
    final auth = context.watch<AuthProvider>();
    final destinations = appData.popularDestinations;
    final filtered = _filtered(destinations);
    final loading = appData.isLoadingHome && destinations.isEmpty;

    // Arranca el avance automático en cuanto hay datos destacados.
    if (!_featPaused && _featTimer == null && destinations.length >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startFeatTimer();
      });
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: loading
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: LoadingShimmer.list(count: 4, height: 140),
                    )
                  : _buildContent(appData, auth, filtered),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader.withOpacity(0.95),
        border: Border(
          bottom: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      child: Column(
        children: [
          // Manejo de arrastre
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.outline,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Todos los destinos',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Rutas interprovinciales en Cuba',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Material(
                color: AppColors.surfaceInput,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.outline),
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.close,
                      size: 20,
                      color: AppColors.onSurfaceSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Barra de búsqueda
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.cardSm,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              border: Border.all(color: AppColors.outline),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.search,
                  size: 18,
                  color: AppColors.onSurfaceSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: AppColors.onSurface),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: 'Buscar provincia o terminal...',
                      hintStyle: theme.textTheme.bodyMedium
                          ?.copyWith(color: AppColors.onSurfaceSecondary),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Píldoras de región
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _regionPill('all', 'Todos'),
                _regionPill('occidente', 'Occidente'),
                _regionPill('centro', 'Centro'),
                _regionPill('oriente', 'Oriente'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _regionPill(String value, String label) {
    final selected = _region == value;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: GestureDetector(
        onTap: () => setState(() => _region = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surfaceInput,
            border: Border.all(color: AppColors.outline),
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: selected
                    ? AppColors.onSurface
                    : AppColors.onSurfaceSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    AppDataProvider appData,
    AuthProvider auth,
    List<DestinationModel> filtered,
  ) {
    if (appData.popularDestinations.isEmpty) {
      return _EmptyDestinations(
        message: 'No hay destinos disponibles por ahora.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, AppSpacing.lg, 0, AppSpacing.xl),
      children: [
        _buildFeaturedSection(auth),
        const SizedBox(height: AppSpacing.xl),
        _buildGridSection(auth, filtered),
      ],
    );
  }

  // ── Rutas destacadas ────────────────────────────────────────────────

  Widget _buildFeaturedSection(AuthProvider auth) {
    final featured = _featured;
    if (featured.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Rutas destacadas',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              _RoundArrowButton(
                icon: Icons.chevron_left,
                onTap:
                    featured.length > 1 ? () => _advanceFeat(-1) : null,
              ),
              const SizedBox(width: AppSpacing.xs),
              _RoundArrowButton(
                icon: Icons.chevron_right,
                onTap: featured.length > 1 ? () => _advanceFeat(1) : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: _featCardHeight,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification &&
                  notification.dragDetails != null) {
                _pauseFeatTimer();
              } else if (notification is ScrollEndNotification) {
                _resumeFeatTimer();
              }
              return false;
            },
            child: ListView.separated(
              controller: _featScroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              physics: const ClampingScrollPhysics(),
              itemCount: featured.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, index) => _FeaturedCard(
                destination: featured[index],
                badge: _badgeFor(featured[index], index),
                currency: auth.currency,
                onTap: () => _selectDestination(featured[index]),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < featured.length; i++)
              GestureDetector(
                onTap: () => _advanceFeat(i - _featIndex),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: i == _featIndex ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color:
                        i == _featIndex ? AppColors.primary : AppColors.outline,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  String _badgeFor(DestinationModel destination, int index) {
    final name = destination.name.toLowerCase();
    if (index == 0) return 'Más solicitada';
    if (name.contains('varadero')) return 'Escapada playa';
    if (_regionOf(destination) == 'oriente') return 'Directo Oriente';
    return 'Ruta destacada';
  }

  // ── Rejilla de provincias ────────────────────────────────────────────

  Widget _buildGridSection(AuthProvider auth, List<DestinationModel> filtered) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Todas las provincias',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${filtered.length} ${filtered.length == 1 ? 'destino' : 'destinos'}',
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: const _EmptyDestinations(
              message: 'No se encontraron destinos para esa búsqueda',
            ),
          )
        else
          GridView.count(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.md,
            childAspectRatio: 173 / 212,
            children: [
              for (final destination in filtered)
                _GridCard(
                  destination: destination,
                  currency: auth.currency,
                  onTap: () => _selectDestination(destination),
                ),
            ],
          ),
      ],
    );
  }
}

// ── Subwidgets privados ────────────────────────────────────────────────

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.destination,
    required this.badge,
    required this.currency,
    required this.onTap,
  });

  final DestinationModel destination;
  final String badge;
  final String currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = destination.description.isNotEmpty
        ? destination.description
        : 'Ruta interprovincial';

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.xl),
      onTap: onTap,
      child: Container(
        width: _DestinationsScreenState._featCardWidth,
        height: _DestinationsScreenState._featCardHeight,
        decoration: BoxDecoration(
          color: AppColors.surfaceContainer,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.outline),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(
                imageUrl: ImageUrlBuilder.buildImageUrl(
                  destination.imagePath,
                  width: 600,
                ),
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: AppColors.surfaceInput),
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
                left: AppSpacing.sm,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHeader.withOpacity(0.8),
                    border:
                        Border.all(color: AppColors.onSurface.withOpacity(0.2)),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
              ),
              const Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: _StarBadge(),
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
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Text(
                                destination.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Flexible(
                              child: Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.onSurfaceTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        destination.priceFrom > 0
                            ? CurrencyFormatter.formatCompact(
                                destination.priceFrom, currency)
                            : 'Consultar',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.link,
                        ),
                      ),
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

class _GridCard extends StatelessWidget {
  const _GridCard({
    required this.destination,
    required this.currency,
    required this.onTap,
  });

  final DestinationModel destination;
  final String currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      onTap: onTap,
      child: Container(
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
                placeholder: (_, __) => Container(color: AppColors.surfaceInput),
                errorWidget: (_, __, ___) => Container(
                  color: AppColors.surfaceInput,
                  child: const Icon(
                    Icons.image_outlined,
                    color: AppColors.onSurfaceSecondary,
                  ),
                ),
              ),
              const Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: _StarBadge(),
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
                      Flexible(
                        child: Text(
                          destination.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                      if (destination.priceFrom > 0) ...[
                        const SizedBox(height: 2),
                        Flexible(
                          child: Text(
                            'Desde ${CurrencyFormatter.formatCompact(destination.priceFrom, currency)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.onSurfaceTertiary,
                            ),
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

class _StarBadge extends StatelessWidget {
  const _StarBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader.withOpacity(0.75),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.onSurface.withOpacity(0.2)),
      ),
      child: const Icon(
        Icons.star,
        size: 16,
        color: AppColors.onSurface,
      ),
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

class _EmptyDestinations extends StatelessWidget {
  const _EmptyDestinations({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        border: Border.all(color: AppColors.outline),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off,
            size: 24,
            color: AppColors.onSurfaceSecondary,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
