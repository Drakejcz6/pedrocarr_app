import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/contact_message_model.dart';
import '../../../data/services/home_service.dart';

/// Abre el modal "Contáctanos" del diseño Stitch como bottom sheet.
///
/// Drag handle, cabecera con título y subtítulo, banner de éxito,
/// campos NOMBRE / CORREO / TELÉFONO / MENSAJE con contador de 1000
/// caracteres y botón "Enviar mensaje".
Future<void> showContactModal(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
        child: const ContactSheet(),
      );
    },
  );
}

/// Contenedor del modal con las esquinas superiores redondeadas.
class ContactSheet extends StatelessWidget {
  const ContactSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.85;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.xl),
      ),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        color: AppColors.surfaceContainer,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.outline,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ),
                const _ContactHeader(),
                const SizedBox(height: AppSpacing.md),
                const ContactForm(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContactHeader extends StatelessWidget {
  const _ContactHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Contáctanos',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Completa el formulario y nuestro equipo responderá a la '
                'mayor brevedad.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.onSurfaceSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Material(
          color: AppColors.surfaceInput,
          shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).maybePop(),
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
    );
  }
}

/// Formulario de contacto reutilizable (modal "Contáctanos" y pantalla
/// de contacto con soporte).
///
/// - Campos: nombre, correo, teléfono y mensaje (máx. 1000 caracteres
///   con contador de color).
/// - Validación de campos requeridos y formatos.
/// - Banner de éxito al enviar y mensaje de error general.
class ContactForm extends StatefulWidget {
  const ContactForm({super.key});

  @override
  State<ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<ContactForm> {
  static const int _maxChars = 1000;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  bool _sending = false;
  bool _sent = false;
  bool _showError = false;
  String _apiError = '';

  @override
  void initState() {
    super.initState();
    _messageController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Color get _counterColor {
    final length = _messageController.text.length;
    if (length >= _maxChars) return AppColors.danger;
    if (length >= 900) return AppColors.link;
    return AppColors.onSurfaceSecondary;
  }

  bool _validate() {
    final name = Validators.name(_nameController.text);
    final email = Validators.email(_emailController.text);
    final phone = Validators.cubanPhone(_phoneController.text);
    final message = Validators.minLength(_messageController.text, 1, 'El mensaje');
    return name == null && email == null && phone == null && message == null;
  }

  Future<void> _submit() async {
    // Cierra el teclado antes de enviar.
    FocusManager.instance.primaryFocus?.unfocus();

    if (!_validate()) {
      setState(() {
        _showError = true;
        _sent = false;
        _apiError = '';
      });
      return;
    }

    setState(() {
      _sending = true;
      _showError = false;
      _apiError = '';
    });

    try {
      await HomeService.instance.sendContactMessage(
        ContactMessageModel(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _phoneController.text.trim(),
          message: _messageController.text.trim(),
        ),
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
      });
      _nameController.clear();
      _emailController.clear();
      _phoneController.clear();
      _messageController.clear();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _apiError = e is ConnectionException
            ? 'Sin conexión. Tu mensaje se enviará cuando haya red.'
            : friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final messageLength = _messageController.text.length;

    return Form(
      autovalidateMode: AutovalidateMode.disabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Banner de éxito ──────────────────────────────────────
          if (_sent) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.15),
                border: Border.all(color: AppColors.primary.withOpacity(0.5)),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, size: 18, color: AppColors.link),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '¡Mensaje enviado! Nuestro equipo te responderá pronto.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // ── Campos ────────────────────────────────────────────────
          _ContactField(
            label: 'NOMBRE',
            icon: Icons.person_outline,
            controller: _nameController,
            hint: 'Ej. Carlos Pérez',
            textInputAction: TextInputAction.next,
          ),
          _ContactField(
            label: 'CORREO',
            icon: Icons.mail_outline,
            controller: _emailController,
            hint: 'nombre@correo.com',
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
          ),
          _ContactField(
            label: 'TELÉFONO',
            icon: Icons.call_outlined,
            controller: _phoneController,
            hint: '+53 5 123 4567',
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            textInputAction: TextInputAction.next,
          ),

          // ── Mensaje con contador ─────────────────────────────────
          Text(
            'MENSAJE',
            style: theme.textTheme.labelSmall?.copyWith(
              letterSpacing: 0.6,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.cardSm,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              border: Border.all(color: AppColors.outline),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: TextField(
              controller: _messageController,
              maxLines: 4,
              maxLength: _maxChars,
              textInputAction: TextInputAction.newline,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: AppColors.onSurface),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                counterText: '',
                hintText: 'Cuéntanos en qué podemos ayudarte...',
                hintStyle: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.onSurfaceSecondary),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '$messageLength / $_maxChars',
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 0.6,
                color: _counterColor,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // ── Error general ───────────────────────────────────────
          if (_showError || _apiError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(
                _apiError.isNotEmpty
                    ? _apiError
                    : 'Por favor completa todos los campos antes de enviar.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.danger,
                  fontSize: 11,
                ),
              ),
            ),

          // ── Botón enviar ─────────────────────────────────────────
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x4D2599EB),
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
                onTap: _sending ? null : _submit,
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.send,
                                size: 20,
                                color: AppColors.onSurface,
                              ),
                              SizedBox(width: AppSpacing.sm),
                              Text(
                                'Enviar mensaje',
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
          ),
        ],
      ),
    );
  }
}

/// Campo del modal con icono, etiqueta superior en mayúsculas y
/// contenedor estilo Stitch.
class _ContactField extends StatelessWidget {
  const _ContactField({
    required this.label,
    required this.icon,
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
  });

  final String label;
  final IconData icon;
  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            letterSpacing: 0.6,
            color: AppColors.onSurfaceSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardSm,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.surfaceInput,
            border: Border.all(color: AppColors.outline),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.onSurfaceSecondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: keyboardType,
                  autofillHints: autofillHints,
                  textInputAction: textInputAction,
                  inputFormatters: keyboardType == TextInputType.phone
                      ? [FilteringTextInputFormatter.allow(RegExp(r'[+\d\s\-()]'))]
                      : null,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: AppColors.onSurface),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: hint,
                    hintStyle: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.onSurfaceSecondary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
