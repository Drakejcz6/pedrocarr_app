import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/carnet_parser.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../data/models/passenger_model.dart';
import '../../../providers/reservation_provider.dart';
import '../../../widgets/calendar_picker_sheet.dart';

/// Paso 2: datos personales de cada pasajero del grupo.
class Step2Passengers extends StatefulWidget {
  const Step2Passengers({
    super.key,
    required this.provider,
    required this.formKey,
  });

  final ReservationProvider provider;
  final GlobalKey<FormState> formKey;

  @override
  State<Step2Passengers> createState() => _Step2PassengersState();
}

class _Step2PassengersState extends State<Step2Passengers> {
  /// Controladores por pasajero para el campo de fecha de nacimiento
  /// (readOnly: solo se rellenan desde el calendario).
  final Map<int, TextEditingController> _birthControllers =
      <int, TextEditingController>{};

  @override
  void dispose() {
    for (final c in _birthControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickBirthDate(
      ReservationProvider provider, int index) async {
    final passenger = provider.passengers[index];
    final picked = await showCalendarPickerSheet(
      context,
      title: 'Fecha de nacimiento',
      helpLabel: 'PASAJERO ${index + 1}',
      confirmLabel: 'Confirmar fecha',
      initialDate: passenger.birthDay,
      allowPastDates: true,
    );
    if (picked != null) {
      provider.updatePassenger(index, birthDay: picked);
    }
  }

  Widget _buildGenreChip({
    required Genre genre,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    final textTheme = Theme.of(context);
    return ChoiceChip(
      label: Text(genre.label),
      selected: selected,
      onSelected: onSelected,
      selectedColor: AppColors.primary,
      showCheckmark: false,
      labelStyle: textTheme.textTheme.labelLarge?.copyWith(
        color: selected ? AppColors.onSurface : AppColors.onSurfaceSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
    );
  }

  Widget _buildPassengerCard(ReservationProvider provider, int index) {
    final passenger = provider.passengers[index];
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Pasajero ${index + 1}',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.md),
          CustomTextField(
            label: 'Nombre',
            prefixIcon: Icons.person_outline,
            validator: (v) => Validators.name(v, label: 'El nombre'),
            onChanged: (v) => provider.updatePassenger(index, firstName: v),
          ),
          const SizedBox(height: AppSpacing.md),
          CustomTextField(
            label: 'Apellidos',
            prefixIcon: Icons.person_outline,
            validator: (v) => Validators.name(v, label: 'Los apellidos'),
            onChanged: (v) => provider.updatePassenger(index, lastName: v),
          ),
          const SizedBox(height: AppSpacing.md),
          CustomTextField(
            label: 'Carnet de identidad',
            prefixIcon: Icons.badge_outlined,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            maxLength: 11,
            validator: (v) => Validators.ci(v),
            onChanged: (v) {
              provider.updatePassenger(index, documentNumber: v);
              // El CI cubano codifica la fecha de nacimiento (YYMMDD):
              // pre-rellenar el campo si aún está vacío (el usuario puede
              // corregirla desde el calendario).
              if (v.trim().length == 11 &&
                  provider.passengers[index].birthDay == null) {
                final born = CarnetParser.birthDateFromCi(v);
                if (born != null) {
                  provider.updatePassenger(index, birthDay: born);
                }
              }
            },
          ),
          const SizedBox(height: AppSpacing.md),
          // Fecha de nacimiento: la exige el backend (clasificación del
          // pasaje y descuentos); el wizard oficial la recoge igualmente.
          Builder(builder: (context) {
            final passenger = provider.passengers[index];
            final controller = _birthControllers.putIfAbsent(
                index, TextEditingController.new);
            final text = passenger.birthDay == null
                ? ''
                : DateFormat('dd/MM/yyyy').format(passenger.birthDay!);
            if (controller.text != text) {
              controller.text = text;
            }
            return CustomTextField(
              label: 'Fecha de nacimiento',
              controller: controller,
              prefixIcon: Icons.cake_outlined,
              readOnly: true,
              hint: 'DD/MM/AAAA',
              suffix: const Icon(Icons.calendar_month_outlined,
                  size: 22, color: AppColors.onSurfaceSecondary),
              onTap: () => _pickBirthDate(provider, index),
              validator: (v) =>
                  passenger.birthDay == null ? 'Selecciona la fecha' : null,
            );
          }),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Género',
            style: textTheme.labelMedium
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              _buildGenreChip(
                genre: Genre.female,
                selected: passenger.genre == Genre.female,
                onSelected: (selected) {
                  if (selected) {
                    provider.updatePassenger(index, genre: Genre.female);
                  }
                },
              ),
              const SizedBox(width: AppSpacing.sm),
              _buildGenreChip(
                genre: Genre.male,
                selected: passenger.genre == Genre.male,
                onSelected: (selected) {
                  if (selected) {
                    provider.updatePassenger(index, genre: Genre.male);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final textTheme = Theme.of(context).textTheme;

    return Form(
      key: widget.formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Datos de los pasajeros',
              style:
                  textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Los datos deben coincidir con el carné de identidad.',
              style: textTheme.bodySmall
                  ?.copyWith(color: AppColors.onSurfaceSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            for (var i = 0; i < provider.passengers.length; i++)
              _buildPassengerCard(provider, i),
          ],
        ),
      ),
    );
  }
}