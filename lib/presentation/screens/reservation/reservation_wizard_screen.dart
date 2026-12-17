import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/reservation_model.dart';
import '../../../data/models/trip_model.dart';
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';
import '../../providers/reservation_provider.dart';
import '../../providers/search_provider.dart';
import 'steps/step1_trip_details.dart';
import 'steps/step2_passengers.dart';
import 'steps/step3_contact.dart';
import 'steps/step4_terms_payment.dart';
import 'steps/step5_review_confirm.dart';

/// Wizard de reserva en 5 pasos: viaje, pasajeros, contacto,
/// pago y términos, y confirmación final.
class ReservationWizardScreen extends StatefulWidget {
  const ReservationWizardScreen({super.key, required this.trip});

  final TripModel trip;

  @override
  State<ReservationWizardScreen> createState() =>
      _ReservationWizardScreenState();
}

class _ReservationWizardScreenState extends State<ReservationWizardScreen> {
  /// Claves de los formularios por paso. Solo los pasos 2 (pasajeros)
  /// y 3 (contacto) montan un [Form]; el resto queda en null y se salta
  /// la validación con el chequeo de currentState.
  final List<GlobalKey<FormState>> _formKeys =
      List.generate(5, (_) => GlobalKey<FormState>());

  static const List<String> _stepTitles = <String>[
    'Datos del viaje',
    'Pasajeros',
    'Contacto',
    'Pago y términos',
    'Confirmar',
  ];

  @override
  void initState() {
    super.initState();
    // Siempre reinicia el wizard al entrar (evita estado heredado de
    // una reserva anterior).
    final provider = context.read<ReservationProvider>();
    final search = context.read<SearchProvider>();
    provider.startWizard(widget.trip, initialPassengers: search.passengers);
  }

  bool _isLastStep(int step) => step == ReservationProvider.totalSteps - 1;

  Future<void> _next() async {
    final provider = context.read<ReservationProvider>();
    final isLastStep = _isLastStep(provider.currentStep);

    if (!isLastStep) {
      final formKey = _formKeys[provider.currentStep];
      if (formKey.currentState != null) {
        if (!formKey.currentState!.validate()) return;
        formKey.currentState!.save();
      }
      provider.advanceStep();
      return;
    }

    // Último paso: revalida los formularios de pasajeros y contacto.
    final formKeysToCheck = <GlobalKey<FormState>>[
      _formKeys[1],
      _formKeys[2],
    ];
    for (final formKey in formKeysToCheck) {
      if (formKey.currentState != null &&
          !formKey.currentState!.validate()) {
        return;
      }
    }
    for (final formKey in formKeysToCheck) {
      formKey.currentState?.save();
    }

    if (!context.read<AuthProvider>().isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Inicia sesión para confirmar tu reserva.'),
        ),
      );
      return;
    }

    final ReservationModel? created = await provider.submitReservation();
    if (!mounted) return;

    if (created == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            provider.submitError.isNotEmpty
                ? provider.submitError
                : 'Revisa los datos e inténtalo de nuevo.',
          ),
        ),
      );
      return;
    }

    await _showSuccessDialog(created);
  }

  Future<void> _showSuccessDialog(ReservationModel created) async {
    final code = created.code.isNotEmpty ? created.code : created.id;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: const BorderSide(color: AppColors.outline),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.check_circle, size: 56, color: AppColors.success),
              const SizedBox(height: AppSpacing.lg),
              Text(
                '¡Reserva creada!',
                textAlign: TextAlign.center,
                style: Theme.of(dialogContext).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Tu código es $code. '
                'Confirma el pago para asegurar tu asiento.',
                textAlign: TextAlign.center,
                style: Theme.of(dialogContext)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.onSurfaceSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: PrimaryButton(
                  label: 'Pagar ahora',
                  icon: Icons.credit_card,
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    Navigator.pushReplacementNamed(
                      context,
                      Routes.payment,
                      arguments: created,
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: PrimaryButton(
                  label: 'Pagar más tarde',
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      Routes.home,
                      (_) => false,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReservationProvider>();
    final textTheme = Theme.of(context).textTheme;

    // Acceso directo sin estado del wizard.
    if (provider.wizardTrip == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reservar viaje')),
        body: ErrorView(
          message: 'No hay viaje seleccionado.',
          onRetry: () => Navigator.pop(context),
        ),
      );
    }

    final isLastStep = _isLastStep(provider.currentStep);

    return Scaffold(
      appBar: AppBar(title: const Text('Reservar viaje')),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // ── Indicador de progreso ─────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'Paso ${provider.currentStep + 1} '
                        'de ${ReservationProvider.totalSteps}',
                        style: textTheme.titleSmall,
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceInput,
                          borderRadius:
                              BorderRadius.circular(AppRadius.full),
                        ),
                        child: Text(
                          _stepTitles[provider.currentStep],
                          style: textTheme.labelMedium
                              ?.copyWith(color: AppColors.onSurfaceSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  LinearProgressIndicator(
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(4),
                    value: (provider.currentStep + 1) /
                        ReservationProvider.totalSteps,
                    color: AppColors.primary,
                    backgroundColor: AppColors.surfaceInput,
                  ),
                ],
              ),
            ),
            // ── Contenido del paso actual ──────────────────────────────
            Expanded(
              child: IndexedStack(
                index: provider.currentStep,
                children: <Widget>[
                  Step1TripDetails(provider: provider),
                  Step2Passengers(provider: provider, formKey: _formKeys[1]),
                  Step3Contact(provider: provider, formKey: _formKeys[2]),
                  Step4TermsPayment(provider: provider),
                  Step5ReviewConfirm(provider: provider),
                ],
              ),
            ),
            // ── Barra inferior de navegación del wizard ────────────────
            Container(
              decoration: const BoxDecoration(
                color: AppColors.surfaceHeader,
                border: Border(
                  top: BorderSide(color: AppColors.outline),
                ),
              ),
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  if (provider.currentStep > 0)
                    OutlinedButton.icon(
                      onPressed: provider.goBackStep,
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Atrás'),
                    )
                  else
                    const SizedBox.shrink(),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: PrimaryButton(
                      label: isLastStep ? 'Confirmar reserva' : 'Continuar',
                      icon: isLastStep
                          ? Icons.check_circle
                          : Icons.arrow_forward,
                      loading: provider.isSubmitting && isLastStep,
                      onPressed: _next,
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
