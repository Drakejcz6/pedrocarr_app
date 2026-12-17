import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../data/models/search_request_model.dart';
import '../../../data/models/trip_model.dart';
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';
import '../../providers/search_provider.dart';

/// Resultados de búsqueda — paridad con `resultado.html`.
///
/// Header inmersivo navy con:
///   - back · logo PEDROCARR · filtro
///   - route title centrado (LA HABANA ⇄ CIEGO DE ÁVILA)
///   - chips de fecha y pasajeros
///   - count de viajes + chip de sort
/// Body:
///   - Lista de trip cards con:
///       · chip de código (`trip.code` = "6005")
///       · badge de asientos real (`seatQuantity - occupiedSeats`)
///       · 3 columnas de horarios (salida | duración+dashed | llegada)
///       · timeline expandible de paradas (`_StopsExpandable`)
///       · comfort strip (busType + amenities + distancia + baggage)
///       · desglose de precios (Adulto · Niño · Bebé) + botón Seleccionar
///   - Estados: loading / error / empty / filtered-empty
/// Modal:
///   - Sort / time / min seats chips + Reset / Aplicar
class SearchResultsScreen extends StatefulWidget {
  const SearchResultsScreen({super.key});

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  // ── Filtros/sort del cliente ────────────────────────────────────────
  String _sortBy = 'best';
  String _timeFilter = 'all';
  int _minSeats = 0;

  // ── Build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SearchProvider>();
    final request = provider.currentRequest;

    final visible = provider.results.isEmpty
        ? const <TripModel>[]
        : _applyFiltersAndSort(provider.results);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(
              context: context,
              provider: provider,
              request: request,
              visibleCount: visible.length,
            ),
            if (provider.resultsFromCache) _buildCacheBanner(),
            Expanded(
              child: _buildBody(
                context: context,
                provider: provider,
                visible: visible,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────

  Widget _buildHeader({
    required BuildContext context,
    required SearchProvider provider,
    required SearchRequestModel? request,
    required int visibleCount,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader,
        border: Border(
          bottom: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        12,
        AppSpacing.lg,
        16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: back · logo · filter
          SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: _buildCircleBtn(
                    icon: Icons.arrow_back,
                    tooltip: 'Volver',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
                _buildLogo(),
                Align(
                  alignment: Alignment.centerRight,
                  child: _buildCircleBtn(
                    icon: Icons.tune,
                    tooltip: 'Filtros y edición',
                    onTap: () => _openFilterModal(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Row 2: route title
          Text(
            _routeTitle(request),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 22 / 16,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          // Row 3: chips fecha + pasajeros
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildHeaderChip(
                icon: Icons.calendar_today,
                label: _formatHeaderDate(request?.date),
              ),
              const SizedBox(width: 8),
              _buildHeaderChip(
                icon: Icons.person,
                label: _passengersLabel(request?.passengers ?? 1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Row 4: count + sort
          Row(
            children: [
              Text(
                '$visibleCount ${visibleCount == 1 ? 'viaje encontrado' : 'viajes encontrados'}',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  height: 14 / 10,
                  color: AppColors.onSurfaceSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              _buildSortChip(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCircleBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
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
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: AppColors.onSurface),
          ),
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
      child: const Text(
        'P',
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildHeaderChip({required IconData icon, required String label}) {
    return Material(
      color: AppColors.surfaceInput,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9999),
        side: BorderSide(color: AppColors.outline),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => _openFilterModal(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AppColors.link),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  height: 14 / 10,
                  color: AppColors.onSurfaceTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSortChip() {
    return Material(
      color: AppColors.surfaceInput,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9999),
        side: BorderSide(color: AppColors.outline),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => _openFilterModal(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.swap_vert, size: 14, color: AppColors.link),
              const SizedBox(width: 6),
              Text(
                _sortLabel(_sortBy),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  height: 14 / 10,
                  color: AppColors.onSurfaceTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Banner de caché ─────────────────────────────────────────────────

  Widget _buildCacheBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      color: const Color(0x1FF59E0B),
      child: const Text(
        'Sin conexión — resultados guardados',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Color(0xFFFCD34D),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ── Body ───────────────────────────────────────────────────────────

  Widget _buildBody({
    required BuildContext context,
    required SearchProvider provider,
    required List<TripModel> visible,
  }) {
    // 1. Loading (sin resultados aún)
    if (provider.isSearching && provider.results.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: CircularProgressIndicator(
            color: AppColors.primary,
            strokeWidth: 2.5,
          ),
        ),
      );
    }

    // 2. Error de búsqueda
    if (provider.searchError.isNotEmpty && provider.results.isEmpty) {
      return _buildErrorState(
        message: provider.searchError,
        onRetry: () => provider.search(
          currency: context.read<AuthProvider>().currency,
        ),
      );
    }

    // 3. Sin resultados de la búsqueda (API vacía)
    if (provider.results.isEmpty) {
      return _buildNoResultsState(context);
    }

    // 4. Resultados existen pero filtros los ocultaron
    if (visible.isEmpty) {
      return _buildFilteredEmptyState();
    }

    // 5. Lista de trip cards
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      itemCount: visible.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => _buildTripCard(
        context: context,
        trip: visible[index],
      ),
    );
  }

  // ── Trip card ──────────────────────────────────────────────────────

  Widget _buildTripCard({
    required BuildContext context,
    required TripModel trip,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.40),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: code chip + seats badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildCodeChip(trip),
              _buildSeatsBadge(trip),
            ],
          ),
          const SizedBox(height: 12),
          // Row 2: 3-column schedule
          _buildScheduleRow(trip),
          // Row 3: stops expandable (contains toggle + timeline)
          if (trip.stops.isNotEmpty) _StopsExpandable(trip: trip),
          const SizedBox(height: 12),
          _buildDashedDivider(),
          const SizedBox(height: 12),
          // Row 4: comfort strip (busType + amenities + distance + baggage)
          _buildComfortStrip(trip),
          const SizedBox(height: 12),
          _buildDashedDivider(),
          const SizedBox(height: 12),
          // Row 5: price breakdown + Seleccionar
          _buildPriceRow(context, trip),
        ],
      ),
    );
  }

  Widget _buildCodeChip(TripModel trip) {
    final label = trip.code.isNotEmpty ? trip.code : trip.id;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: AppColors.outline),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          height: 14 / 10,
          color: AppColors.onSurface,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _buildSeatsBadge(TripModel trip) {
    final seats = trip.seatsAvailable;
    final Color bg;
    final Color border;
    final Color text;
    final IconData icon;
    final String label;

    if (seats == 0) {
      bg = const Color(0xFFF59E0B).withOpacity(0.15);
      border = const Color(0xFFFBBF24).withOpacity(0.4);
      text = const Color(0xFFFCD34D);
      icon = Icons.warning;
      label = 'Completo';
    } else if (seats < 10) {
      bg = const Color(0xFFF59E0B).withOpacity(0.15);
      border = const Color(0xFFFBBF24).withOpacity(0.4);
      text = const Color(0xFFFCD34D);
      icon = Icons.warning;
      label = '¡Solo $seats asientos!';
    } else {
      bg = const Color(0xFF22C55E).withOpacity(0.15);
      border = const Color(0xFF34D399).withOpacity(0.4);
      text = const Color(0xFF6EE7B7);
      icon = Icons.check_circle;
      label = '$seats asientos';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: text),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              height: 14 / 10,
              color: text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleRow(TripModel trip) {
    final dep = trip.departureTime.isNotEmpty ? trip.departureTime : '—';
    final arr = trip.arrivalTime.isNotEmpty ? trip.arrivalTime : '—';
    final duration = trip.durationLabel;
    final isNextDay = trip.arrivesNextDay;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Columna izquierda: salida + origen
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dep,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 26 / 20,
                  color: AppColors.onSurface,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                trip.originName.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 20 / 14,
                  color: AppColors.onSurfaceTertiary,
                ),
              ),
            ],
          ),
        ),
        // Columna central: duración + dashed line + bus icon
        Expanded(
          flex: 3,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Text(
                  duration,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    height: 14 / 10,
                    color: AppColors.onSurfaceTertiary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 24,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    _buildDashedLine(
                      color: AppColors.onSurfaceSecondary,
                      height: 1,
                    ),
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.directions_bus,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Columna derecha: llegada (+1) + destino
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    arr,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 26 / 20,
                      color: AppColors.onSurface,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (isNextDay) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceInput,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: AppColors.outline),
                      ),
                      child: const Text(
                        '(+1)',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          height: 14 / 10,
                          color: AppColors.onSurfaceTertiary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                trip.destinationName.toUpperCase(),
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 20 / 14,
                  color: AppColors.onSurfaceTertiary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildComfortStrip(TripModel trip) {
    final chips = <Widget>[];

    // Bus type
    if (trip.busType.isNotEmpty) {
      chips.add(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.directions_bus, size: 16, color: AppColors.link),
          const SizedBox(width: 4),
          Text(
            trip.busType,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              height: 15 / 11,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
        ],
      ));
    }

    // Amenities
    for (final amenity in trip.amenities) {
      chips.add(_buildComfortChip(
        icon: _amenityIcon(amenity),
        label: amenity,
      ));
    }

    // Distance
    if (trip.distance > 0) {
      final km = trip.distance.truncateToDouble() == trip.distance
          ? trip.distance.toStringAsFixed(0)
          : trip.distance.toStringAsFixed(1);
      chips.add(_buildInlineChip(icon: Icons.route, label: '$km km'));
    }

    // Baggage
    if (trip.bagsLimit > 0) {
      chips.add(_buildInlineChip(
        icon: Icons.luggage,
        label:
            '${trip.bagsLimit} × ${trip.bagWeight.toStringAsFixed(0)} kg + mano',
      ));
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: chips,
    );
  }

  IconData _amenityIcon(String amenity) {
    final lower = amenity.toLowerCase();
    if (lower.contains('aire') || lower.contains('air')) return Icons.ac_unit;
    if (lower.contains('reclin') || lower.contains('seat')) {
      return Icons.airline_seat_recline_normal;
    }
    if (lower.contains('wifi')) return Icons.wifi;
    if (lower.contains('tv') || lower.contains('video')) return Icons.tv;
    return Icons.check_circle_outline;
  }

  Widget _buildComfortChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.onSurfaceSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              height: 14 / 10,
              color: AppColors.onSurfaceTertiary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineChip({required IconData icon, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.onSurfaceSecondary),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w400,
            height: 15 / 11,
            color: AppColors.onSurfaceSecondary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(BuildContext context, TripModel trip) {
    final breakdownParts = <String>[];
    if (trip.priceAdult > 0) {
      breakdownParts.add('Adulto ${_formatAmountShort(trip.priceAdult)}');
    }
    if (trip.priceChild > 0) {
      breakdownParts.add('Niño ${_formatAmountShort(trip.priceChild)}');
    }
    breakdownParts.add(
      trip.priceBaby > 0
          ? 'Bebé ${_formatAmountShort(trip.priceBaby)}'
          : 'Bebé Gratis',
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                breakdownParts.join(' · '),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  height: 14 / 10,
                  color: AppColors.onSurfaceSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    _formatAmount(trip.totalPrice, trip.currency),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 26 / 20,
                      color: AppColors.onSurface,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'por adulto',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      height: 14 / 10,
                      color: AppColors.onSurfaceSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          height: 44,
          child: ElevatedButton(
            onPressed: trip.isSoldOut ? null : () => _selectTrip(context, trip),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.surfaceInput,
              disabledForegroundColor: AppColors.onSurfaceSecondary,
              elevation: 4,
              shadowColor: AppColors.primary.withOpacity(0.28),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  trip.isSoldOut ? 'Completo' : 'Seleccionar',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 18 / 13,
                  ),
                ),
                if (!trip.isSoldOut) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward, size: 16),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Empty / error states ───────────────────────────────────────────

  Widget _buildNoResultsState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.outline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.outline),
                ),
                child: Icon(
                  Icons.directions_bus_outlined,
                  size: 20,
                  color: AppColors.link,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Sin viajes disponibles',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 22 / 16,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'No encontramos salidas para esa fecha. Prueba con otro día u otra ruta.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  height: 15 / 11,
                  color: AppColors.onSurfaceSecondary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surfaceInput,
                    foregroundColor: AppColors.onSurface,
                    side: const BorderSide(color: AppColors.outline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Cambiar búsqueda',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 16 / 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilteredEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.outline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.outline),
                ),
                child: Icon(
                  Icons.search_off,
                  size: 20,
                  color: AppColors.link,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Sin viajes para este filtro',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 22 / 16,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Prueba ampliar la franja horaria o restablecer los filtros activos.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  height: 15 / 11,
                  color: AppColors.onSurfaceSecondary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: OutlinedButton(
                  onPressed: _resetFilters,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surfaceInput,
                    foregroundColor: AppColors.onSurface,
                    side: const BorderSide(color: AppColors.outline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Restablecer filtros',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 16 / 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState({
    required String message,
    required VoidCallback onRetry,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.outline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 32,
                color: AppColors.danger,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 20 / 14,
                  color: AppColors.onSurfaceSecondary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: onRetry,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Filter modal ───────────────────────────────────────────────────

  Future<void> _openFilterModal(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _FilterSheet(
        sortBy: _sortBy,
        timeFilter: _timeFilter,
        minSeats: _minSeats,
        onChanged: (sort, time, seats) {
          setState(() {
            _sortBy = sort;
            _timeFilter = time;
            _minSeats = seats;
          });
        },
        onReset: _resetFilters,
      ),
    );
  }

  void _resetFilters() {
    setState(() {
      _sortBy = 'best';
      _timeFilter = 'all';
      _minSeats = 0;
    });
  }

  // ── Navegación ─────────────────────────────────────────────────────

  void _selectTrip(BuildContext context, TripModel trip) {
    context.read<SearchProvider>().selectTrip(trip);
    Navigator.pushNamed(context, Routes.wizard, arguments: trip);
  }

  // ── Filters/sort logic ─────────────────────────────────────────────

  List<TripModel> _applyFiltersAndSort(List<TripModel> source) {
    final filtered = source.where((t) {
      if (_timeFilter != 'all') {
        final hour = _extractHour(t.departureTime);
        final matches = (_timeFilter == 'morning' && hour >= 6 && hour < 12) ||
            (_timeFilter == 'afternoon' && hour >= 12 && hour < 18) ||
            (_timeFilter == 'night' && hour >= 18 && hour <= 23);
        if (!matches) return false;
      }
      if (_minSeats > 0 && t.seatsAvailable < _minSeats) return false;
      return true;
    }).toList();

    if (_sortBy == 'earliest') {
      filtered.sort(
        (a, b) => _extractHour(a.departureTime)
            .compareTo(_extractHour(b.departureTime)),
      );
    } else if (_sortBy == 'fastest') {
      filtered.sort((a, b) => a.durationMinutes.compareTo(b.durationMinutes));
    } else if (_sortBy == 'seats') {
      filtered.sort((a, b) => b.seatsAvailable.compareTo(a.seatsAvailable));
    }

    return filtered;
  }

  // ── Helpers ────────────────────────────────────────────────────────

  String _routeTitle(SearchRequestModel? request) {
    if (request == null) return 'Resultados';
    return '${request.originName.toUpperCase()} ⇄ ${request.destinationName.toUpperCase()}';
  }

  String _formatHeaderDate(DateTime? date) {
    if (date == null) return '—';
    const days = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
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
    return '${days[date.weekday - 1]} ${date.day} ${months[date.month - 1]}';
  }

  String _passengersLabel(int count) {
    return '$count ${count == 1 ? 'Adulto' : 'Adultos'}';
  }

  String _sortLabel(String sort) {
    switch (sort) {
      case 'earliest':
        return 'Más temprano';
      case 'fastest':
        return 'Menor duración';
      case 'seats':
        return 'Más asientos';
      case 'best':
      default:
        return 'Mejor horario';
    }
  }

  int _extractHour(String time) {
    if (time.isEmpty) return 0;
    final parts = time.split(':');
    if (parts.isEmpty) return 0;
    return int.tryParse(parts.first) ?? 0;
  }

  String _formatAmount(double amount, String currency) {
    final intPart = amount.truncate();
    final formatted = intPart.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]} ',
        );
    return '$formatted $currency';
  }

  String _formatAmountShort(double amount) {
    final intPart = amount.truncate();
    return intPart.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]} ',
        );
  }

  Widget _buildDashedDivider() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 8).floor();
        return Row(
          children: List.generate(
            count,
            (_) => Expanded(
              child: Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                color: AppColors.outline,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDashedLine({required Color color, double height = 1}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 8).floor();
        return Row(
          children: List.generate(
            count,
            (_) => Expanded(
              child: Container(
                height: height,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                color: color,
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Filter sheet ──────────────────────────────────────────────────────

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.sortBy,
    required this.timeFilter,
    required this.minSeats,
    required this.onChanged,
    required this.onReset,
  });

  final String sortBy;
  final String timeFilter;
  final int minSeats;
  final void Function(String sort, String time, int minSeats) onChanged;
  final VoidCallback onReset;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String _sort;
  late String _time;
  late int _seats;

  @override
  void initState() {
    super.initState();
    _sort = widget.sortBy;
    _time = widget.timeFilter;
    _seats = widget.minSeats;
  }

  void _apply() {
    widget.onChanged(_sort, _time, _seats);
    Navigator.of(context).pop();
  }

  void _reset() {
    setState(() {
      _sort = 'best';
      _time = 'all';
      _seats = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.outline),
          left: BorderSide(color: AppColors.outline),
          right: BorderSide(color: AppColors.outline),
        ),
      ),
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: 20,
        bottom: MediaQuery.of(context).padding.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.outline,
                borderRadius: BorderRadius.circular(9999),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Icon(Icons.tune, size: 18, color: AppColors.link),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Filtros y orden',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        height: 22 / 16,
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      'Ajusta cómo se muestran los resultados',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        height: 14 / 10,
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: AppColors.surfaceInput,
                shape: CircleBorder(side: BorderSide(color: AppColors.outline)),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).pop(),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.close,
                      size: 18,
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSectionTitle('Ordenar por'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildChip(
                label: 'Mejor horario',
                selected: _sort == 'best',
                onTap: () => setState(() => _sort = 'best'),
              ),
              _buildChip(
                label: 'Más temprano',
                selected: _sort == 'earliest',
                onTap: () => setState(() => _sort = 'earliest'),
              ),
              _buildChip(
                label: 'Menor duración',
                selected: _sort == 'fastest',
                onTap: () => setState(() => _sort = 'fastest'),
              ),
              _buildChip(
                label: 'Más asientos',
                selected: _sort == 'seats',
                onTap: () => setState(() => _sort = 'seats'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSectionTitle('Horario de salida'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildChip(
                label: 'Todos',
                selected: _time == 'all',
                onTap: () => setState(() => _time = 'all'),
              ),
              _buildChip(
                label: 'Mañana (06–12h)',
                selected: _time == 'morning',
                onTap: () => setState(() => _time = 'morning'),
              ),
              _buildChip(
                label: 'Tarde (12–18h)',
                selected: _time == 'afternoon',
                onTap: () => setState(() => _time = 'afternoon'),
              ),
              _buildChip(
                label: 'Noche (18–24h)',
                selected: _time == 'night',
                onTap: () => setState(() => _time = 'night'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSectionTitle('Disponibilidad mínima'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildChip(
                label: 'Cualquiera',
                selected: _seats == 0,
                onTap: () => setState(() => _seats = 0),
              ),
              _buildChip(
                label: '10+ asientos',
                selected: _seats == 10,
                onTap: () => setState(() => _seats = 10),
              ),
              _buildChip(
                label: '35+ asientos',
                selected: _seats == 35,
                onTap: () => setState(() => _seats = 35),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                flex: 1,
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: _reset,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surfaceInput,
                      foregroundColor: AppColors.onSurface,
                      side: const BorderSide(color: AppColors.outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Restablecer',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 16 / 12,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _apply,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 4,
                      shadowColor: AppColors.primary.withOpacity(0.28),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Aplicar',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 18 / 13,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String text) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        height: 14 / 10,
        color: AppColors.onSurfaceSecondary,
      ),
    );
  }

  Widget _buildChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surfaceInput,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9999),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.outline,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              height: 14 / 10,
              color: selected ? Colors.white : AppColors.onSurfaceTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Stops expandable ──────────────────────────────────────────────────

/// Sección expandible con la línea de tiempo de paradas + política de
/// equipaje. Se integra dentro del trip card justo debajo de la fila de
/// horarios.
class _StopsExpandable extends StatefulWidget {
  const _StopsExpandable({required this.trip});
  final TripModel trip;

  @override
  State<_StopsExpandable> createState() => _StopsExpandableState();
}

class _StopsExpandableState extends State<_StopsExpandable> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final count = trip.stopsCount;
    if (trip.stops.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Toggle button (centrado)
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  count == 1 ? '1 parada' : '$count paradas',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    height: 14 / 10,
                    color: AppColors.link,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  _expanded ? Icons.expand_less : Icons.expand_more,
                  size: 14,
                  color: AppColors.link,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Timeline
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: _buildTimeline(context, trip),
          crossFadeState:
              _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 220),
          sizeCurve: Curves.easeOut,
        ),
      ],
    );
  }

  Widget _buildTimeline(BuildContext context, TripModel trip) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceInput.withOpacity(0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outline),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < trip.stops.length; i++)
            _buildStopRow(trip.stops[i], isLast: i == trip.stops.length - 1),
          const SizedBox(height: 8),
          // Link a política de equipaje
          InkWell(
            onTap: () => _showBaggagePolicy(context, trip),
            borderRadius: BorderRadius.circular(9),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.luggage, size: 14, color: AppColors.link),
                  SizedBox(width: 6),
                  Text(
                    'Política de equipaje',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      height: 14 / 10,
                      color: AppColors.link,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStopRow(TripStop stop, {required bool isLast}) {
    final isOrigin = stop.isOrigin;
    final isDestination = stop.isDestination;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Column con dot + línea vertical
          SizedBox(
            width: 16,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: isOrigin || isDestination
                          ? AppColors.primary
                          : AppColors.surfaceContainer,
                      shape: BoxShape.circle,
                      border: isOrigin || isDestination
                          ? null
                          : Border.all(color: AppColors.primary, width: 2),
                    ),
                    child: isDestination
                        ? const Icon(Icons.flag, size: 10, color: Colors.white)
                        : null,
                  ),
                ),
                if (!isLast)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: SizedBox(
                      height: 40,
                      child: LayoutBuilder(
                        builder: (ctx, c) {
                          final count = (c.maxHeight / 6).floor();
                          return Column(
                            children: List.generate(
                              count,
                              (_) => Container(
                                width: 1,
                                height: 3,
                                margin: const EdgeInsets.symmetric(vertical: 1),
                                color: AppColors.outline,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Contenido: nombre + tiempos + espera
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stop.name.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 20 / 14,
                    color: AppColors.onSurface,
                  ),
                ),
                if (isOrigin)
                  const Text(
                    'Salida',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      height: 14 / 10,
                      color: AppColors.onSurfaceSecondary,
                    ),
                  )
                else if (isDestination)
                  Text(
                    'Llegada · ${stop.arrivalTime ?? '—'}',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      height: 14 / 10,
                      color: AppColors.onSurfaceSecondary,
                    ),
                  )
                else ...[
                  Text(
                    'llega ${stop.arrivalTime ?? '—'} · sale ${stop.departureTime ?? '—'}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      height: 15 / 11,
                      color: AppColors.onSurfaceTertiary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (stop.stopDurationMin != null && stop.stopDurationMin! > 0)
                    Text(
                      '${stop.stopDurationMin} min de espera',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        height: 14 / 10,
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                ],
              ],
            ),
          ),
          // Hora + distancia
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (isOrigin && stop.departureTime != null)
                Text(
                  stop.departureTime!,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 20 / 14,
                    color: AppColors.onSurface,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              if (stop.distanceFromPrev != null)
                Text(
                  '${stop.distanceFromPrev!.truncateToDouble() == stop.distanceFromPrev ? stop.distanceFromPrev!.toStringAsFixed(0) : stop.distanceFromPrev!.toStringAsFixed(1)} km',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    height: 14 / 10,
                    color: AppColors.onSurfaceSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showBaggagePolicy(BuildContext context, TripModel trip) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceContainer,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: AppColors.outline),
        ),
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 20,
          bottom: MediaQuery.of(context).padding.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outline,
                  borderRadius: BorderRadius.circular(9999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceInput,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppColors.outline),
                  ),
                  child: Icon(Icons.luggage, size: 18, color: AppColors.link),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Política de equipaje',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 22 / 16,
                          color: AppColors.onSurface,
                        ),
                      ),
                      Text(
                        'Viaje ${trip.code} · ${trip.originName} → ${trip.destinationName}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          height: 14 / 10,
                          color: AppColors.onSurfaceSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Material(
                  color: AppColors.surfaceInput,
                  shape: CircleBorder(
                    side: BorderSide(color: AppColors.outline),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(ctx).pop(),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        Icons.close,
                        size: 18,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _baggageItem(
              icon: Icons.work,
              title:
                  'Equipaje en bodega · ${trip.bagsLimit} × ${trip.bagWeight.toStringAsFixed(0)} kg',
              description: 'Incluido en el pasaje. Hasta 160 cm lineales '
                  '(alto + ancho + largo), etiquetado en terminal antes del embarque.',
            ),
            _baggageItem(
              icon: Icons.backpack,
              title: 'Equipaje de mano · Hasta 5 kg',
              description:
                  'Una mochila o bolso personal que quepa bajo el asiento '
                  'o en el portaequipaje superior sin obstruir el pasillo.',
            ),
            _baggageItem(
              icon: Icons.info_outline,
              title: 'Exceso y artículos especiales',
              description: 'Bultos adicionales sujetos a espacio en bodega. '
                  'No se permiten líquidos inflamables, cilindros de gas ni baterías sueltas.',
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Entendido',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 18 / 13,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _baggageItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceInput.withOpacity(0.7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.outline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 18, color: AppColors.link),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 20 / 14,
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      height: 15 / 11,
                      color: AppColors.onSurfaceTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
