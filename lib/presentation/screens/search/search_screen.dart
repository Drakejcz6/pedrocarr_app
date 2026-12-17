import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../data/models/destination_model.dart';
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';
import '../../providers/search_provider.dart';

/// Búsqueda de pasajes — diseño Stitch (`pedrocarr_buscar_viajes.html`).
///
/// Header oscuro con:
///   - back button · logo PEDROCARR centrado · botón explorar
///   - label "Explorar rutas en Cuba" + título "Buscar viajes"
/// Search card solapada 48px sobre el header:
///   - input de búsqueda libre (filtra por nombre/descripción)
///   - pills de filtro: Todos · Directos · Occidente · Centro · Oriente
/// Secciones:
///   - Búsquedas recientes (in-memory, máx. 5)
///   - Rutas disponibles (destinations del `SearchProvider`)
///   - Empty / error / loading states
///
/// Al tocar una ruta se setea el destino en el provider y se dispara
/// `search()`, navegando a `Routes.searchResults`.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _headerKey = GlobalKey();

  String _activeFilter = 'all';

  /// Altura estimada del header hasta la primera medición real.
  /// Cálculo del diseño: pt-md 12 + fila iconos 44 + gap lg 16 + label 16
  /// + gap xs 4 + headline 34 + pb 64 = 190.
  double _headerHeight = 190;

  bool _didInitialMeasure = false;

  /// Búsquedas recientes (in-memory). Se pierden al reabrir la app.
  /// TODO: persistir con TokenStorage o SharedPreferences si se quiere
  /// mantener el historial entre sesiones.
  final List<_RecentSearch> _recentSearches = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _didInitialMeasure = true;
      _measureHeader();
      final provider = context.read<SearchProvider>();
      if (provider.origins.isEmpty) {
        provider.loadCatalogs();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _measureHeader() {
    final ctx = _headerKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject();
    if (box is RenderBox && box.hasSize && mounted) {
      final h = box.size.height;
      if ((h - _headerHeight).abs() > 0.5) {
        setState(() => _headerHeight = h);
      }
    }
  }

  List<DestinationModel> _filteredDestinations(SearchProvider provider) {
    final q = _searchController.text.toLowerCase().trim();
    return provider.destinations.where((d) {
      if (q.isEmpty) return true;
      final name = d.name.toLowerCase();
      final desc = d.description.toLowerCase();
      return name.contains(q) || desc.contains(q);
    }).toList();
  }

  Future<void> _selectDestination(DestinationModel dest) async {
    final provider = context.read<SearchProvider>();
    final auth = context.read<AuthProvider>();

    provider.setDestination(dest);
    if (provider.travelDate == null) {
      provider.setDate(DateTime.now().add(const Duration(days: 1)));
    }
    if (provider.passengers < 1) {
      provider.setPassengers(1);
    }

    // Push al historial de recientes
    setState(() {
      _recentSearches.removeWhere((r) => r.destinationId == dest.id);
      _recentSearches.insert(
        0,
        _RecentSearch(
          destinationId: dest.id,
          destinationName: dest.name,
          timestamp: DateTime.now(),
        ),
      );
      if (_recentSearches.length > 5) {
        _recentSearches.removeRange(5, _recentSearches.length);
      }
    });

    final ok = await provider.search(currency: auth.currency);
    if (!mounted) return;
    if (ok) {
      Navigator.pushNamed(context, Routes.searchResults);
    } else if (provider.searchError.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(provider.searchError)));
    }
  }

  // ── Build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SearchProvider>();

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            // Header fijo (detrás).
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _buildHeader(key: _headerKey),
            ),
            // Content (scroll) empieza 48px antes del borde inferior del
            // header → search card solapada (patrón `-mt-[48px]` del HTML).
            Positioned.fill(
              top: _headerHeight - 48,
              child: SingleChildScrollView(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      child: _buildSearchCard(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _buildRecentSection(),
                    const SizedBox(height: AppSpacing.xl),
                    _buildRoutesSection(provider),
                    const SizedBox(height: AppSpacing.xxl),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────

  Widget _buildHeader({Key? key}) {
    return Container(
      key: key,
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader,
        border: Border(
          bottom: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      padding: const EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.md,
        bottom: 64, // extra para el overlap de la search card
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: _buildIconBtn(
                    icon: Icons.arrow_back,
                    tooltip: 'Volver',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
                _buildCenteredLogo(),
                Align(
                  alignment: Alignment.centerRight,
                  child: _buildIconBtn(
                    icon: Icons.explore_outlined,
                    tooltip: 'Ver mapa de destinos',
                    onTap: () => Navigator.pushNamed(
                      context,
                      Routes.destinations,
                    ),
                    iconColor: AppColors.link,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Explorar rutas en Cuba',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 16 / 12,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Buscar viajes',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 34 / 28,
              letterSpacing: -0.3,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surfaceInput,
        shape: CircleBorder(side: BorderSide(color: AppColors.outline)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 20,
              color: iconColor ?? AppColors.onSurface,
            ),
          ),
        ),
      ),
    );
  }

  /// Logo PEDROCARR centrado — solo la "P" en una caja redondeada
  /// (paridad con el SVG del HTML).
  Widget _buildCenteredLogo() {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outline.withOpacity(0.8)),
      ),
      padding: const EdgeInsets.all(4),
      child: SvgPicture.string(
        '''<svg viewBox="25 95 350 350" xmlns="http://www.w3.org/2000/svg"><path d="M208.759 214.569V191.604L261.272 226.006L208.726 260.443V239.137C188.183 238.532 91.9495 240.606 90.8281 335.18V424.494H172.305V340.394H198.925C214.359 340.581 229.71 338.112 244.306 333.094C257.524 328.497 269.549 321.008 279.505 311.172C289.635 300.949 297.405 288.633 302.268 275.087C307.65 260.779 310.341 244.333 310.341 225.748V224.862C310.341 206.57 307.65 190.497 302.268 176.645C296.885 162.793 289.41 151.276 279.841 142.096C269.995 132.79 258.218 125.768 245.349 121.531C231.893 116.934 217.005 114.642 200.686 114.657H90.8281V118.526C91.8598 213.156 188.16 215.23 208.737 214.602" fill="#FFFFFF"/></svg>''',
      ),
    );
  }

  // ── Search card ────────────────────────────────────────────────────

  Widget _buildSearchCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.45),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Search input
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outline),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppColors.outline),
                  ),
                  child: Icon(Icons.search, size: 18, color: AppColors.link),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'DESTINO O TERMINAL',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          height: 14 / 10,
                          color: AppColors.onSurfaceSecondary,
                        ),
                      ),
                      TextField(
                        controller: _searchController,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 20 / 14,
                          color: AppColors.onSurface,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: 'Buscar provincia, terminal o ruta...',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 20 / 14,
                            color: AppColors.onSurfaceSecondary,
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  Tooltip(
                    message: 'Limpiar búsqueda',
                    child: Material(
                      color: AppColors.surfaceContainer,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: Icon(
                            Icons.close,
                            size: 16,
                            color: AppColors.onSurfaceSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // Filter pills
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(color: AppColors.outline.withOpacity(0.7)),
            ),
            padding: const EdgeInsets.all(4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildPill('Todos', 'all'),
                  _buildPill('Directos', 'direct'),
                  _buildPill('Occidente', 'occidente'),
                  _buildPill('Centro', 'centro'),
                  _buildPill('Oriente', 'oriente'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPill(String label, String filter) {
    final active = _activeFilter == filter;
    return InkWell(
      borderRadius: BorderRadius.circular(9999),
      onTap: () => setState(() => _activeFilter = filter),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9999),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 16 / 12,
              color:
                  active ? AppColors.onSurface : AppColors.onSurfaceSecondary,
            ),
          ),
        ),
      ),
    );
  }

  // ── Recent searches ────────────────────────────────────────────────

  Widget _buildRecentSection() {
    if (_recentSearches.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Búsquedas recientes',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 22 / 16,
                  color: AppColors.onSurface,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _recentSearches.clear()),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.link,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 0),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Limpiar',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 16 / 12,
                    color: AppColors.link,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ..._recentSearches.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: _buildRecentItem(r),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentItem(_RecentSearch recent) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          final provider = context.read<SearchProvider>();
          final match = provider.destinations
              .where((d) => d.id == recent.destinationId)
              .toList();
          if (match.isNotEmpty) _selectDestination(match.first);
        },
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.outline),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.outline),
                ),
                child: Icon(Icons.history, size: 18, color: AppColors.link),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      recent.destinationName,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 20 / 14,
                        color: AppColors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      _formatDate(recent.timestamp),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        height: 15 / 11,
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.north_west,
                size: 18,
                color: AppColors.onSurfaceSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Routes section ─────────────────────────────────────────────────

  Widget _buildRoutesSection(SearchProvider provider) {
    final destinations = _filteredDestinations(provider);
    final isLoading = provider.isLoadingCatalogs && destinations.isEmpty;
    final hasError = provider.catalogError.isNotEmpty && destinations.isEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Rutas disponibles',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 22 / 16,
                  color: AppColors.onSurface,
                ),
              ),
              Text(
                '${destinations.length} ${destinations.length == 1 ? 'ruta' : 'rutas'}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 16 / 12,
                  color: AppColors.onSurfaceSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (isLoading)
            ...List.generate(
              3,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _buildSkeleton(),
              ),
            )
          else if (hasError)
            _buildErrorState(provider.catalogError, provider)
          else if (destinations.isEmpty)
            _buildEmptyState()
          else
            ...destinations.map(
              (d) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _buildRouteCard(d),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRouteCard(DestinationModel dest) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _selectDestination(dest),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.outline),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      dest.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 20 / 15,
                        color: AppColors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (dest.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        dest.description,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          height: 15 / 11,
                          color: AppColors.onSurfaceSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        'Directo',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          height: 14 / 10,
                          color: AppColors.link,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'DESDE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      height: 14 / 10,
                      color: AppColors.onSurfaceSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '—',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 22 / 16,
                      color: AppColors.link,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkeleton() {
    return Container(
      height: 80,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outline),
      ),
    );
  }

  Widget _buildErrorState(String message, SearchProvider provider) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          Icon(Icons.error_outline, size: 32, color: AppColors.danger),
          const SizedBox(height: AppSpacing.md),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 20 / 14,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            onPressed: () => provider.loadCatalogs(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onSurface,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9999),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
            ),
            child: const Text(
              'Reintentar',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 18 / 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.outline),
            ),
            child: Icon(
              Icons.search_off,
              size: 24,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Sin coincidencias',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 22 / 16,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'No encontramos rutas con ese término. Prueba con otra provincia o limpia los filtros.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              height: 15 / 11,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            onPressed: () {
              _searchController.clear();
              setState(() => _activeFilter = 'all');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onSurface,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9999),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
            ),
            child: const Text(
              'Ver todas las rutas',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 18 / 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }
}

class _RecentSearch {
  final int destinationId;
  final String destinationName;
  final DateTime timestamp;
  const _RecentSearch({
    required this.destinationId,
    required this.destinationName,
    required this.timestamp,
  });
}
