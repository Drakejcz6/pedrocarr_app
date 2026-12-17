import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/constants/app_constants.dart';

/// Resultado de la hoja de pasajeros.
class PassengerCounts {
  const PassengerCounts({required this.adults, required this.childrenAges});

  final int adults;

  /// Una edad (2–11) por niño. El backend aplica la tarifa de niño a
  /// cada entrada del array `capacity.children` del payload de búsqueda
  /// (verificado en vivo 2026-12-17: edad 8 → priceChild; edad ≥12 →
  /// tarifa de adulto).
  final List<int> childrenAges;

  int get children => childrenAges.length;
  int get total => adults + children;
}

/// Edad por defecto de un niño recién añadido. Dentro del rango 2–11
/// todas las edades producen la misma tarifa de niño en la búsqueda,
/// así que el valor es solo un punto de partida ajustable.
const int _kDefaultChildAge = 8;

/// Bottom sheet de pasajeros según el diseño Stitch.
///
/// - Fila "Adultos" (12 años o más) con contador.
/// - Fila "Niños" (2 a 11 años) con contador y, debajo, un selector de
///   edad por niño (la edad viaja en el payload de `/search-front`).
/// - Botón "Aplicar".
///
/// Reglas: mínimo 1 adulto, máximo `AppConstants.maxPassengers`
/// pasajeros en total.
Future<PassengerCounts?> showPassengersPickerSheet(
  BuildContext context, {
  required int adults,
  required List<int> childrenAges,
}) {
  return showModalBottomSheet<PassengerCounts>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _PassengersSheet(
      adults: adults,
      childrenAges: childrenAges,
    ),
  );
}

class _PassengersSheet extends StatefulWidget {
  const _PassengersSheet({required this.adults, required this.childrenAges});

  final int adults;
  final List<int> childrenAges;

  @override
  State<_PassengersSheet> createState() => _PassengersSheetState();
}

class _PassengersSheetState extends State<_PassengersSheet> {
  late int _adults =
      widget.adults.clamp(1, AppConstants.maxPassengers).toInt();
  late final List<int> _childrenAges = List<int>.of(widget.childrenAges);

  int get _total => _adults + _childrenAges.length;

  void _change(bool adult, int delta) {
    setState(() {
      if (adult) {
        _adults = (_adults + delta)
            .clamp(1, AppConstants.maxPassengers)
            .toInt();
      } else {
        // La cantidad de niños es la longitud de la lista de edades:
        // crecer añade la edad por defecto, decrecer recorta del final.
        final target = _childrenAges.length + delta;
        while (_childrenAges.length < target &&
            _total < AppConstants.maxPassengers) {
          _childrenAges.add(_kDefaultChildAge);
        }
        while (_childrenAges.length > target && _childrenAges.isNotEmpty) {
          _childrenAges.removeLast();
        }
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
          for (var i = 0; i < excess && _childrenAges.isNotEmpty; i++) {
            _childrenAges.removeLast();
          }
        }
      }
    });
  }

  void _setChildAge(int index, int age) {
    setState(() => _childrenAges[index] = age);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        // Con varios niños (hasta 5 filas de edad) la hoja puede
        // superar la altura disponible en pantallas pequeñas.
        child: SingleChildScrollView(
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
                value: _childrenAges.length,
                canDec: _childrenAges.isNotEmpty,
                canInc: _total < AppConstants.maxPassengers,
                onChanged: (delta) => _change(false, delta),
              ),
              // ── Edad de cada niño ────────────────────────────────
              for (var i = 0; i < _childrenAges.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: _ChildAgeRow(
                    label: 'Niño ${i + 1}',
                    age: _childrenAges[i],
                    onChanged: (age) => _setChildAge(i, age),
                  ),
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
                    PassengerCounts(
                      adults: _adults,
                      childrenAges: List<int>.of(_childrenAges),
                    ),
                  ),
                  child: const Text('Aplicar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fila de selección de edad de un niño (2–11).
class _ChildAgeRow extends StatelessWidget {
  const _ChildAgeRow({
    required this.label,
    required this.age,
    required this.onChanged,
  });

  final String label;
  final int age;
  final ValueChanged<int> onChanged;

  static const List<int> _ages = <int>[2, 3, 4, 5, 6, 7, 8, 9, 10, 11];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        border: Border.all(color: AppColors.outline),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text('$label · edad', style: theme.textTheme.bodyMedium),
          ),
          DropdownButton<int>(
            value: age,
            underline: const SizedBox.shrink(),
            style: theme.textTheme.titleSmall
                ?.copyWith(color: AppColors.onSurface),
            items: <DropdownMenuItem<int>>[
              for (final a in _ages)
                DropdownMenuItem<int>(value: a, child: Text('$a años')),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ],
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
        color: enabled
            ? AppColors.surfaceContainer
            : AppColors.surfaceContainer.withOpacity(0.5),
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