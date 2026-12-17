import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../providers/reservation_provider.dart';

/// Paso 3: teléfono y correo de contacto del grupo.
class Step3Contact extends StatefulWidget {
  const Step3Contact({
    super.key,
    required this.provider,
    required this.formKey,
  });

  final ReservationProvider provider;
  final GlobalKey<FormState> formKey;

  @override
  State<Step3Contact> createState() => _Step3ContactState();
}

class _Step3ContactState extends State<Step3Contact> {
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
              'Datos de contacto',
              style:
                  textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Te contactaremos si hay cambios en tu viaje.',
              style: textTheme.bodySmall
                  ?.copyWith(color: AppColors.onSurfaceSecondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  CustomTextField(
                    label: 'Teléfono',
                    hint: '+53 5xxxxxxx',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    validator: (v) => Validators.cubanPhone(v),
                    onChanged: provider.setContactPhone,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  CustomTextField(
                    label: 'Correo electrónico (opcional)',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty)
                            ? null
                            : Validators.email(v),
                    onChanged: provider.setContactEmail,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Usaremos estos datos solo para avisos de tu reserva.',
              style: textTheme.labelMedium
                  ?.copyWith(color: AppColors.onSurfaceSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
