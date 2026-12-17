import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/constants/app_constants.dart';

/// Resultado de la hoja de pasajeros.
class PassengerCounts {
  const PassengerCounts({required this.adults, required this.children});

  final int adults;
  final int children;

  int get total => adults + children;
}

/// Bottom sheet de pasajeros según el diseño Stitch.
///
/// - Fila "Adultos" (12 años o más) con contador.
/// - Fila "Niños" (2 a 11 años) con contador.
/// - Botón "Aplicar".
///
/// Reglas: mínimo 1 adulto, máximo `AppConstants.maxPassengers`
/// pasajeros en total.
Future<PassengerCounts?> showPassengersPickerSheet(
  BuildContext context, {
  required int adults,
  required int children,
}) {
  return showModalBottomSheet<PassengerCounts>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _PassengersSheet(
      adults: adults,
      children: children,
    ),
  );
}

class _PassengersSheet extends StatefulWidget {
  const _PassengersSheet({required this.adults, required this.children});

  final int adults;
  final int children;

  @override
  State<_PassengersSheet> createState() => _PassengersSheetState();
}

class _PassengersSheetState extends State<_PassengersSheet> {
  late int _adults = widget.adults;
  late int _children = widget.children;

  int get _total => _adults + _children;

  void _change(bool adult, int delta) {
    setState(() {
      if (adult) {
        _adults = (_adults + delta).clamp(1, AppConstants.maxPassengers).toInt();
      } else {
        _children = (_children + delta)
            .clamp(0, AppConstants.maxPassengers - 1)
            .toInt();
      }
      // Límite global de pasajeros: si se supera, se corrige el
      // contador que acaba de cambiar.
      final excess = _total - AppConstants.maxPassengers;
      if (excess > 0) {
        if (adult) {
          _adults = (_adults - excess)
              .clamp(1, AppConstants.maxPassengers)
              .toInt();
        } else {
          _children = (_children - excess)
              .clamp(0, AppConstants.maxPassengers - 1)
              .toInt();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
                  child: Text('Pasajeros', style: theme.textTheme.titleLarge),
                ),
                Material(
                  color: AppColors.surfaceInput,
                  shape: const CircleBorder(
                    side: BorderSide(color: AppColors.outline),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).pop(),
                    child: const SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.close,
                        size: 18,
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            _CounterRow(
              label: 'Adultos',
              hint: '12 años o más',
              value: _adults,
              canDec: _adults > 1,
              canInc: _total < AppConstants.maxPassengers,
              onChanged: (delta) => _change(true, delta),
            ),
            const SizedBox(height: AppSpacing.sm),
            _CounterRow(
              label: 'Niños',
              hint: '2 a 11 años',
              value: _children,
              canDec: _children > 0,
              canInc: _total < AppConstants.maxPassengers,
              onChanged: (delta) => _change(false, delta),
            ),
            const SizedBox(height: AppSpacing.md),

            // ── Aplicar ─────────────────────────────────────────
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
                onPressed: () => Navigator.pop(
                  context,
                  PassengerCounts(adults: _adults, children: _children),
                ),
                child: const Text('Aplicar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CounterRow extends StatelessWidget {
  const _CounterRow({
    required this.label,
    required this.hint,
    required this.value,
    required this.canDec,
    required this.canInc,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final int value;
  final bool canDec;
  final bool canInc;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        border: Border.all(color: AppColors.outline),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.onSurfaceSecondary),
                ),
              ],
            ),
          ),
          _RoundIconButton(
            icon: Icons.remove,
            onTap: canDec ? () => onChanged(-1) : null,
          ),
          SizedBox(
            width: 24,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
          _RoundIconButton(
            icon: Icons.add,
            onTap: canInc ? () => onChanged(1) : null,
          ),
        ],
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
    final enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Material(
        color: enabled ? AppColors.surfaceContainer : AppColors.surfaceContainer.withOpacity(0.5),
        shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              icon,
              size: 18,
              color: enabled
                  ? AppColors.onSurface
                  : AppColors.onSurfaceSecondary.withOpacity(0.4),
            ),
          ),
        ),
      ),
    );
  }
}
