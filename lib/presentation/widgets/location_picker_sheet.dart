import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';

/// Opción del selector de origen/destino (hoja "Seleccionar origen" /
/// "Seleccionar destino" del diseño Stitch).
class LocationOption {
  const LocationOption({
    required this.id,
    required this.name,
    this.subtitle = '',
    this.icon = Icons.location_on_outlined,
  });

  final int id;
  final String name;
  final String subtitle;
  final IconData icon;
}

/// Bottom sheet para elegir origen o destino.
///
/// Réplica del "Terminal Selector Sheet": cabecera con título y cierre,
/// barra de búsqueda redondeada ("Buscar provincia o terminal...") y
/// lista filtrable de terminales con check del seleccionado.
///
/// Devuelve la opción elegida o `null` si se cancela.
Future<LocationOption?> showLocationPickerSheet(
  BuildContext context, {
  required String title,
  required List<LocationOption> options,
  int? selectedId,
  String searchHint = 'Buscar provincia o terminal...',
}) {
  return showModalBottomSheet<LocationOption>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _LocationPickerSheet(
      title: title,
      options: options,
      selectedId: selectedId,
      searchHint: searchHint,
    ),
  );
}

class _LocationPickerSheet extends StatefulWidget {
  const _LocationPickerSheet({
    required this.title,
    required this.options,
    required this.selectedId,
    required this.searchHint,
  });

  final String title;
  final List<LocationOption> options;
  final int? selectedId;
  final String searchHint;

  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Refiltra la lista mientras se escribe.
    _searchController.addListener(() => setState(() {}));
  }

  String get _query {
    final q = _searchController.text.trim().toLowerCase();
    return q;
  }

  List<LocationOption> get _filtered {
    final q = _query;
    if (q.isEmpty) return widget.options;
    return widget.options
        .where(
          (o) =>
              o.name.toLowerCase().contains(q) ||
              o.subtitle.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = MediaQuery.of(context).size.height * 0.72;
    final filtered = _filtered;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: height,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Drag handle ─────────────────────────────────────
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.outline,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // ── Cabecera ────────────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: Text(widget.title, style: theme.textTheme.titleLarge),
                    ),
                    _CloseButton(onTap: () => Navigator.of(context).pop()),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // ── Barra de búsqueda ────────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceInput,
                    border: Border.all(color: AppColors.outline),
                    borderRadius: BorderRadius.circular(AppRadius.full),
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
                          focusNode: _focusNode,
                          textInputAction: TextInputAction.search,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: AppColors.onSurface),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: widget.searchHint,
                            hintStyle: theme.textTheme.bodyMedium
                                ?.copyWith(color: AppColors.onSurfaceSecondary),
                          ),
                        ),
                      ),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _searchController,
                        builder: (context, value, _) {
                          if (value.text.isEmpty) return const SizedBox.shrink();
                          return GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            child: const Icon(
                              Icons.close,
                              size: 16,
                              color: AppColors.onSurfaceSecondary,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // ── Lista de terminales ──────────────────────────────
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.search_off,
                                size: 28,
                                color: AppColors.onSurfaceSecondary,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'No se encontraron terminales',
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(color: AppColors.onSurfaceSecondary),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(
                            height: AppSpacing.xs,
                          ),
                          itemBuilder: (context, index) {
                            final option = filtered[index];
                            final selected = option.id == widget.selectedId;
                            return _LocationRow(
                              option: option,
                              selected: selected,
                              onTap: () => Navigator.of(context).pop(option),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final LocationOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? AppColors.primary.withOpacity(0.12)
          : AppColors.surfaceInput,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  border: Border.all(color: AppColors.outline),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  option.icon,
                  size: 18,
                  color: selected ? AppColors.onSurface : AppColors.link,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (option.subtitle.isNotEmpty)
                      Text(
                        option.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.onSurfaceSecondary),
                      ),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle, size: 20, color: AppColors.link),
            ],
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceInput,
      shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.close, size: 18, color: AppColors.onSurfaceSecondary),
        ),
      ),
    );
  }
}
