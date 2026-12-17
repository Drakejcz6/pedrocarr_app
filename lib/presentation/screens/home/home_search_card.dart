import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../data/models/destination_model.dart';
import '../../../data/models/origin_model.dart';
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';
import '../../providers/search_provider.dart';
import '../../widgets/calendar_picker_sheet.dart';
import '../../widgets/location_picker_sheet.dart';
import '../../widgets/passengers_picker_sheet.dart';

/// Tipo de viaje seleccionable en la tarjeta de búsqueda.
enum TripType { simple, round, multi }

/// Tramo del constructor de "Varios destinos".
class _RouteSegment {
  _RouteSegment();

  OriginModel? origin;
  DestinationModel? destination;
  DateTime? date;

  bool get isComplete => origin != null && destination != null && date != null;
}

/// Tarjeta de búsqueda del inicio
///
/// Estructura:
/// - `padding: 20` (AppSpacing.card)
/// - `gap: 16` entre bloques (AppSpacing.lg)
/// - Tabs con `gap: 4` entre ellos (HTML `gap-1`)
/// - Botón de swap flotante con `ring-4` de surface-container
/// - Search button con shadow `rgba(37,99,235,0.30)`
class HomeSearchCard extends StatefulWidget {
  const HomeSearchCard({super.key});

  @override
  State<HomeSearchCard> createState() => _HomeSearchCardState();
}

class _HomeSearchCardState extends State<HomeSearchCard> {
  TripType _tripType = TripType.simple;
  DateTime? _returnDate;
  int _adults = 1;
  final List<int> _childrenAges = <int>[];
  final List<_RouteSegment> _segments = [];

  int get _children => _childrenAges.length;

  @override
  void initState() {
    super.initState();
    final provider = context.read<SearchProvider>();
    _adults = provider.adults.clamp(1, 6).toInt();
    _childrenAges.addAll(provider.childrenAges.take(6 - _adults));
    _segments
      ..add(_RouteSegment())
      ..add(_RouteSegment());
  }

  // ── Utilidades ──────────────────────────────────────────────────────

  String _formatDate(DateTime date) =>
      DateFormat('EEEE, d MMM y', 'es').format(date);

  String get _passengersSummary {
    if (_adults <= 0) return '1 adulto';
    final buffer = StringBuffer();
    buffer.write('$_adults ');
    buffer.write(_adults == 1 ? 'adulto' : 'adultos');
    if (_children > 0) {
      buffer.write(', ');
      buffer.write('$_children ');
      buffer.write(_children == 1 ? 'niño' : 'niños');
    }
    return buffer.toString();
  }

  List<LocationOption> _originOptions(SearchProvider provider) {
    return provider.origins
        .map(
          (o) => LocationOption(
            id: o.id,
            name: o.name,
            subtitle: o.description,
            icon: Icons.location_on_outlined,
          ),
        )
        .toList(growable: false);
  }

  List<LocationOption> _destinationOptions(SearchProvider provider) {
    return provider.destinations
        .map(
          (d) => LocationOption(
            id: d.id,
            name: d.name,
            subtitle: d.description,
            icon: Icons.flag_outlined,
          ),
        )
        .toList(growable: false);
  }

  OriginModel? _findOrigin(SearchProvider provider, int id) {
    for (final o in provider.origins) {
      if (o.id == id) return o;
    }
    return null;
  }

  DestinationModel? _findDestination(SearchProvider provider, int id) {
    for (final d in provider.destinations) {
      if (d.id == id) return d;
    }
    return null;
  }

  // ── Acciones ────────────────────────────────────────────────────────

  Future<void> _pickOrigin() async {
    final provider = context.read<SearchProvider>();
    final selected = await showLocationPickerSheet(
      context,
      title: 'Seleccionar origen',
      options: _originOptions(provider),
      selectedId: provider.originId,
    );
    if (selected == null) return;
    final origin = _findOrigin(provider, selected.id);
    if (origin != null) provider.setOrigin(origin);
  }

  Future<void> _pickDestination() async {
    final provider = context.read<SearchProvider>();
    final selected = await showLocationPickerSheet(
      context,
      title: 'Seleccionar destino',
      options: _destinationOptions(provider),
      selectedId: provider.destinationId,
    );
    if (selected == null) return;
    final destination = _findDestination(provider, selected.id);
    if (destination != null) provider.setDestination(destination);
  }

  Future<void> _pickSegmentOrigin(int index) async {
    final provider = context.read<SearchProvider>();
    final selected = await showLocationPickerSheet(
      context,
      title: 'Origen · Tramo ${index + 1}',
      options: _originOptions(provider),
      selectedId: _segments[index].origin?.id,
    );
    if (selected == null) return;
    final origin = _findOrigin(provider, selected.id);
    if (origin == null || !mounted) return;
    setState(() => _segments[index].origin = origin);
  }

  Future<void> _pickSegmentDestination(int index) async {
    final provider = context.read<SearchProvider>();
    final selected = await showLocationPickerSheet(
      context,
      title: 'Destino · Tramo ${index + 1}',
      options: _destinationOptions(provider),
      selectedId: _segments[index].destination?.id,
    );
    if (selected == null) return;
    final destination = _findDestination(provider, selected.id);
    if (destination == null || !mounted) return;
    setState(() => _segments[index].destination = destination);
  }

  Future<void> _pickDate() async {
    final provider = context.read<SearchProvider>();
    final picked = await showCalendarPickerSheet(
      context,
      title: 'Selecciona fecha de ida',
      initialDate: provider.travelDate,
    );
    if (picked == null) return;
    if (!mounted) return;
    provider.setDate(picked);
    if (_returnDate != null && _returnDate!.isBefore(picked)) {
      setState(() => _returnDate = null);
    }
  }

  Future<void> _pickReturnDate() async {
    final provider = context.read<SearchProvider>();
    final outbound = provider.travelDate;
    final picked = await showCalendarPickerSheet(
      context,
      title: 'Selecciona fecha de regreso',
      initialDate: _returnDate ?? outbound,
      helpLabel: 'CALENDARIO DE VIAJE',
    );
    if (picked == null) return;
    if (!mounted) return;
    setState(() => _returnDate = picked);
  }

  Future<void> _pickSegmentDate(int index) async {
    final picked = await showCalendarPickerSheet(
      context,
      title: 'Fecha · Tramo ${index + 1}',
      initialDate: _segments[index].date,
    );
    if (picked == null) return;
    if (!mounted) return;
    setState(() => _segments[index].date = picked);
  }

  Future<void> _pickPassengers() async {
    final result = await showPassengersPickerSheet(
      context,
      adults: _adults,
      childrenAges: _childrenAges,
    );
    if (result == null) return;
    if (!mounted) return;
    setState(() {
      _adults = result.adults;
      _childrenAges
        ..clear()
        ..addAll(result.childrenAges);
    });
    context.read<SearchProvider>().setPassengers(
      result.adults,
      childrenAges: result.childrenAges,
    );
  }

  void _swapRoute() {
    final provider = context.read<SearchProvider>();
    if (provider.originId == null || provider.destinationId == null) {
      showAppToast(context, 'Selecciona origen y destino para intercambiar');
      return;
    }
    provider.swapOriginDestination();
  }

  void _removeSegment(int index) {
    if (_segments.length <= 2) return;
    setState(() => _segments.removeAt(index));
  }

  void _addSegment() {
    if (_segments.length >= 4) return;
    setState(() => _segments.add(_RouteSegment()));
  }

  Future<void> _search() async {
    final provider = context.read<SearchProvider>();

    if (_tripType == TripType.multi) {
      final first = _segments.firstWhere((s) => s.isComplete,
          orElse: () => _segments.first);
      if (!first.isComplete) {
        showAppToast(
            context, 'Completa origen, destino y fecha del primer tramo');
        return;
      }
      provider
        ..setOrigin(first.origin!)
        ..setDestination(first.destination!)
        ..setDate(first.date!);
      final ok = await _runSearch(provider);
      if (ok && mounted) {
        showAppToast(
          context,
          'Mostrando el Tramo 1 — cada tramo se reserva aparte',
        );
      }
      return;
    }

    if (!provider.canSearch) {
      showAppToast(context, 'Completa origen, destino y fecha');
      return;
    }
    await _runSearch(provider);
  }

  Future<bool> _runSearch(SearchProvider provider) async {
    final ok = await provider.search(
      currency: context.read<AuthProvider>().currency,
    );
    if (!mounted) return ok;
    if (ok) {
      Navigator.pushNamed(context, Routes.searchResults);
    } else {
      showAppToast(
        context,
        provider.searchError.isNotEmpty
            ? provider.searchError
            : 'No se pudo completar la búsqueda',
      );
    }
    return ok;
  }

  // ── Construcción ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SearchProvider>();

    return Container(
      // HTML: p-card = 20px (era 16px)
      padding: const EdgeInsets.all(AppSpacing.card),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.outline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTripTabs(),
          const SizedBox(height: AppSpacing.lg),
          if (_tripType == TripType.multi)
            _buildMultiRouteSection()
          else ...[
            _buildRouteFields(provider),
            const SizedBox(height: AppSpacing.lg),
            _buildDateFields(provider),
            const SizedBox(height: AppSpacing.lg),
          ],
          _buildPassengersField(),
          const SizedBox(height: AppSpacing.lg),
          _buildSearchButton(provider),
        ],
      ),
    );
  }

  // ── Pestañas de tipo de viaje ───────────────────────────────────────

  Widget _buildTripTabs() {
    const labels = ['Viaje simple', 'Ida y regreso', 'Varios destinos'];
    const types = [TripType.simple, TripType.round, TripType.multi];

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        border: Border.all(color: AppColors.outline.withOpacity(0.7)),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            // HTML: gap-1 = 4px entre tabs
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: _TripTab(
                label: labels[i],
                active: _tripType == types[i],
                onTap: () => setState(() => _tripType = types[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Origen / destino con botón de intercambio ────────────────────────

  Widget _buildRouteFields(SearchProvider provider) {
    return Stack(
      children: [
        Column(
          children: [
            _FieldTile(
              icon: Icons.location_on,
              label: 'ORIGEN',
              value: provider.originName.isNotEmpty
                  ? provider.originName
                  : 'Selecciona el origen',
              subtitle: provider.originName.isNotEmpty
                  ? _originSubtitle(provider)
                  : null,
              emphasized: provider.originName.isEmpty,
              trailing: Icons.chevron_right,
              onTap: _pickOrigin,
            ),
            const SizedBox(height: AppSpacing.fieldGap),
            _FieldTile(
              icon: Icons.flag_outlined,
              label: 'DESTINO',
              value: provider.destinationName.isNotEmpty
                  ? provider.destinationName
                  : 'Selecciona el destino',
              subtitle: provider.destinationName.isNotEmpty
                  ? _destinationSubtitle(provider)
                  : null,
              emphasized: provider.destinationName.isEmpty,
              trailing: Icons.chevron_right,
              onTap: _pickDestination,
            ),
          ],
        ),
        Positioned(
          top: 0,
          bottom: 0,
          right: AppSpacing.md,
          child: Align(
            alignment: Alignment.center,
            child: _SwapButton(onTap: _swapRoute),
          ),
        ),
      ],
    );
  }

  String _originSubtitle(SearchProvider provider) {
    final origin = provider.originId == null
        ? null
        : _findOrigin(provider, provider.originId!);
    final desc = origin?.description ?? '';
    return desc.isNotEmpty ? desc : 'Terminal de salida';
  }

  String _destinationSubtitle(SearchProvider provider) {
    final destination = provider.destinationId == null
        ? null
        : _findDestination(provider, provider.destinationId!);
    final desc = destination?.description ?? '';
    return desc.isNotEmpty ? desc : 'Terminal de llegada';
  }

  // ── Fechas ───────────────────────────────────────────────────────────

  Widget _buildDateFields(SearchProvider provider) {
    final travelDate = provider.travelDate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FieldTile(
          icon: Icons.calendar_today_outlined,
          label: 'FECHA IDA',
          value: travelDate != null
              ? _formatDate(travelDate)
              : 'Selecciona la fecha',
          emphasized: travelDate == null,
          trailing: Icons.chevron_right,
          onTap: _pickDate,
        ),
        if (_tripType == TripType.round) ...[
          const SizedBox(height: AppSpacing.sm),
          _FieldTile(
            icon: Icons.event_repeat_outlined,
            label: 'FECHA REGRESO',
            value: _returnDate != null
                ? _formatDate(_returnDate!)
                : 'Selecciona la fecha',
            emphasized: _returnDate == null,
            trailing: Icons.chevron_right,
            onTap: _pickReturnDate,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'El tramo de regreso se reserva como un viaje aparte.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.onSurfaceSecondary,
                  fontSize: 11,
                ),
          ),
        ],
      ],
    );
  }

  // ── Varios destinos ─────────────────────────────────────────────────

  Widget _buildMultiRouteSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _segments.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          _buildSegmentCard(i),
        ],
        const SizedBox(height: AppSpacing.md),
        _AddRouteButton(
          enabled: _segments.length < 4,
          onTap: _addSegment,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Cada tramo se busca y se reserva por separado. Mínimo 2 rutas.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.onSurfaceSecondary,
                fontSize: 11,
              ),
        ),
      ],
    );
  }

  Widget _buildSegmentCard(int index) {
    final segment = _segments[index];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput.withOpacity(0.4),
        border: Border.all(color: AppColors.outline),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'RUTA ${index + 1}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.6,
                        color: AppColors.link,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              if (_segments.length > 2)
                Material(
                  color: AppColors.surfaceContainer,
                  shape: const CircleBorder(
                    side: BorderSide(color: AppColors.outline),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _removeSegment(index),
                    child: const SizedBox(
                      width: 28,
                      height: 28,
                      child: Icon(
                        Icons.close,
                        size: 16,
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _FieldTile.compact(
            icon: Icons.location_on,
            label: 'ORIGEN',
            value: segment.origin?.name ?? 'Selecciona el origen',
            emphasized: segment.origin == null,
            onTap: () => _pickSegmentOrigin(index),
          ),
          const SizedBox(height: AppSpacing.fieldGap),
          _FieldTile.compact(
            icon: Icons.flag_outlined,
            label: 'DESTINO',
            value: segment.destination?.name ?? 'Selecciona el destino',
            emphasized: segment.destination == null,
            onTap: () => _pickSegmentDestination(index),
          ),
          const SizedBox(height: AppSpacing.fieldGap),
          _FieldTile.compact(
            icon: Icons.calendar_today_outlined,
            label: 'FECHA',
            value: segment.date != null
                ? _formatDate(segment.date!)
                : 'Selecciona la fecha',
            emphasized: segment.date == null,
            onTap: () => _pickSegmentDate(index),
          ),
        ],
      ),
    );
  }

  // ── Pasajeros ────────────────────────────────────────────────────────

  Widget _buildPassengersField() {
    return _FieldTile(
      icon: Icons.group_outlined,
      label: 'PASAJEROS',
      value: _passengersSummary,
      trailing: Icons.keyboard_arrow_down,
      onTap: _pickPassengers,
    );
  }

  // ── Botón de búsqueda ────────────────────────────────────────────────

  Widget _buildSearchButton(SearchProvider provider) {
    final searching = provider.isSearching;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        // HTML: shadow-[0px_6px_20px_rgba(37,99,235,0.30)]
        // primary = 0x2563EB, alpha 0.30 = 0x4D → 0x4D2563EB
        boxShadow: const [
          BoxShadow(
            color: Color(0x4D2563EB),
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: searching ? null : _search,
          child: SizedBox(
            height: 56,
            child: Center(
              child: searching
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.search,
                            size: 22, color: AppColors.onSurface),
                        SizedBox(width: AppSpacing.sm),
                        Text(
                          'Buscar pasajes',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onSurface,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Subwidgets privados ────────────────────────────────────────────────

class _TripTab extends StatelessWidget {
  const _TripTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.full),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.25),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: active ? AppColors.onSurface : AppColors.onSurfaceSecondary,
          ),
        ),
      ),
    );
  }
}

/// Campo estilo Stitch: tile de icono + etiqueta superior + valor +
/// subtítulo opcional + icono al final.
class _FieldTile extends StatelessWidget {
  const _FieldTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.emphasized = false,
  }) : compact = false;

  const _FieldTile.compact({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.emphasized = false,
  }) : compact = true;

  final IconData icon;
  final String label;
  final String value;
  final String? subtitle;
  final IconData? trailing;
  final VoidCallback onTap;
  final bool emphasized;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.surfaceInput,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? AppSpacing.md : AppSpacing.cardSm,
            vertical: compact ? AppSpacing.sm : AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: compact ? 32 : 36,
                height: compact ? 32 : 36,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  border: Border.all(color: AppColors.outline),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  icon,
                  size: compact ? 16 : 18,
                  color: AppColors.link,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.6,
                        fontSize: 10,
                        height: 14 / 10,
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: emphasized
                            ? AppColors.onSurfaceSecondary
                            : AppColors.onSurface,
                        fontSize: compact ? 14 : 15,
                        fontWeight: FontWeight.w600,
                        height: compact ? 20 / 14 : 20 / 15,
                      ),
                    ),
                    if (subtitle != null && !compact) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.onSurfaceSecondary,
                          fontSize: 11,
                          height: 15 / 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null)
                Icon(trailing, size: 20, color: AppColors.onSurfaceSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwapButton extends StatelessWidget {
  const _SwapButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.surfaceContainer, width: 4),
        ),
        child: const Icon(
          Icons.swap_vert,
          size: 20,
          color: AppColors.onSurface,
        ),
      ),
    );
  }
}

class _AddRouteButton extends StatelessWidget {
  const _AddRouteButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceInput.withOpacity(0.6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color:
              enabled ? AppColors.outline : AppColors.outline.withOpacity(0.5),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add,
                size: 18,
                color: enabled ? AppColors.link : AppColors.onSurfaceSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Agregar otra ruta',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color:
                      enabled ? AppColors.link : AppColors.onSurfaceSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}