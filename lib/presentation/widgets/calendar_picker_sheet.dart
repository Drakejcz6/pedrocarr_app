import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/config/app_theme.dart';

/// Calendario mensual en bottom sheet según el diseño Stitch.
///
/// - Cabecera con título y botón de cierre.
/// - Navegador de mes (anterior / siguiente) en píldora.
/// - Cabecera de semana L M X J V S D.
/// - Rejilla de días: seleccionado con fondo primary, hoy con borde,
///   días pasados deshabilitados.
/// - Botón "Confirmar fecha".
///
/// Devuelve la `DateTime` elegida o `null` si se cancela.
Future<DateTime?> showCalendarPickerSheet(
  BuildContext context, {
  required String title,
  DateTime? initialDate,
  String confirmLabel = 'Confirmar fecha',
  String helpLabel = 'CALENDARIO DE VIAJE',
  bool allowPastDates = false,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _CalendarSheet(
      title: title,
      helpLabel: helpLabel,
      initialDate: initialDate,
      confirmLabel: confirmLabel,
      allowPastDates: allowPastDates,
    ),
  );
}

class _CalendarSheet extends StatefulWidget {
  const _CalendarSheet({
    required this.title,
    required this.helpLabel,
    required this.initialDate,
    required this.confirmLabel,
    this.allowPastDates = false,
  });

  final String title;
  final String helpLabel;
  final DateTime? initialDate;
  final String confirmLabel;

  /// `true` permite elegir días anteriores a hoy (p. ej. fecha de
  /// nacimiento de un pasajero). Por defecto solo se permiten fechas
  /// futuras (calendario de viaje).
  final bool allowPastDates;

  @override
  State<_CalendarSheet> createState() => _CalendarSheetState();
}

class _CalendarSheetState extends State<_CalendarSheet> {
  static const List<String> _weekDays = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  late DateTime _month;
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final initial = widget.initialDate;
    _month = DateTime(initial?.year ?? today.year, initial?.month ?? today.month);
    if (initial != null &&
        (widget.allowPastDates || !initial.isBefore(_dayStart(today)))) {
      _selected = _dayStart(initial);
    }
  }

  static DateTime _dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

  void _changeMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  String get _monthLabel {
    final raw = DateFormat('MMMM y', 'es').format(_month);
    return '${raw[0].toUpperCase()}${raw.substring(1)}';
  }

  /// Lista de días del mes con desplazamiento para que la columna 0 sea
  /// lunes (ISO), rellena con null los huecos.
  List<DateTime?> _buildCells() {
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final offset = (first.weekday - 1) % 7; // lunes = 0
    final cells = List<DateTime?>.filled(offset, null, growable: true);
    for (var d = 1; d <= daysInMonth; d++) {
      cells.add(DateTime(_month.year, _month.month, d));
    }
    return cells;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = _dayStart(DateTime.now());
    final cells = _buildCells();
    final canGoPrev =
        widget.allowPastDates || !_month.isBefore(DateTime(today.year, today.month));

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Drag handle ─────────────────────────────────────────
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

            // ── Cabecera ────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.helpLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 0.6,
                          color: AppColors.onSurfaceSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(widget.title, style: theme.textTheme.titleLarge),
                    ],
                  ),
                ),
                _RoundIconButton(
                  icon: Icons.close,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // ── Navegador de mes ────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceInput,
                border: Border.all(color: AppColors.outline),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Row(
                children: [
                  _RoundIconButton(
                    icon: Icons.chevron_left,
                    onTap: canGoPrev ? () => _changeMonth(-1) : null,
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        _monthLabel,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  _RoundIconButton(
                    icon: Icons.chevron_right,
                    onTap: () => _changeMonth(1),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // ── Cabecera de la semana ────────────────────────────────
            Row(
              children: [
                for (final day in _weekDays)
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                        child: Text(
                          day,
                          style: theme.textTheme.labelSmall?.copyWith(
                            letterSpacing: 0.6,
                            color: AppColors.onSurfaceSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),

            // ── Rejilla de días ──────────────────────────────────────
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: AppSpacing.xs,
                crossAxisSpacing: AppSpacing.xs,
              ),
              itemCount: cells.length,
              itemBuilder: (context, index) {
                final date = cells[index];
                if (date == null) return const SizedBox.shrink();
                final isPast = date.isBefore(today);
                final isDisabled = isPast && !widget.allowPastDates;
                final isSelected =
                    _selected != null && date == _selected;
                final isToday = date == today;
                return InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  onTap: isDisabled
                      ? null
                      : () => setState(() => _selected = date),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primary : null,
                      border: !isSelected && isToday
                          ? Border.all(color: AppColors.link)
                          : null,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${date.day}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isDisabled
                            ? AppColors.onSurfaceSecondary.withOpacity(0.35)
                            : (isSelected ? AppColors.onSurface : null),
                        fontWeight: isSelected ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),

            // ── Confirmar ───────────────────────────────────────────
            SizedBox(
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                onPressed:
                    _selected == null ? null : () => Navigator.pop(context, _selected),
                child: Text(widget.confirmLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onTap == null
          ? AppColors.surfaceInput.withOpacity(0.5)
          : Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(
            icon,
            size: 20,
            color: onTap == null
                ? AppColors.onSurfaceSecondary.withOpacity(0.4)
                : AppColors.onSurface,
          ),
        ),
      ),
    );
  }
}
