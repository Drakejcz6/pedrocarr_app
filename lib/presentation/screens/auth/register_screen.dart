import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/utils/carnet_parser.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/pedrocarr_logo.dart';
import '../../../data/models/passenger_model.dart' show Genre;
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';
import 'qr_scanner_screen.dart';

/// Registro de cuenta — diseño Stitch (register v2).
///
/// Estructura alineada con el HTML de diseño:
/// - **Header oscuro** (`surfaceHeader` + patrón de puntos) con botón
///   atrás, logo "P" de PEDROCARR y título/subtítulo centrados.
/// - **Sheet elevada** (`surfaceContainer`) con `-24 px` de solape y
///   esquinas superiores redondeadas.
/// - **8 campos** estilo "filled": Nombre, Apellidos, Carnet de
///   identidad, Teléfono, Género (chips), Correo, Contraseña y
///   Repetir Contraseña.
/// - **Términos** con checkbox marcado por defecto y enlaces.
/// - **CTA "Crear cuenta"** (52 px) + divider + botón Google.
/// - **Footer** "¿Ya tienes cuenta? Inicia sesión".
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  final TextEditingController _ciController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  final FocusNode _firstNameFocus = FocusNode();
  final FocusNode _lastNameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();
  final FocusNode _ciFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();

  /// Género seleccionado (null = sin elegir todavía).
  Genre? _genre;

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _termsAccepted = true;

  /// Icono oficial de Google (4 paths del brand kit).
  static const String _googleIconSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" fill="#4285F4"/>
  <path d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" fill="#34A853"/>
  <path d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93l2.85-2.22.81-.62z" fill="#FBBC05"/>
  <path d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z" fill="#EA4335"/>
</svg>''';

  // ── Ciclo de vida ──────────────────────────────────────────────────

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _ciController.dispose();
    _phoneController.dispose();
    _firstNameFocus.dispose();
    _lastNameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    _ciFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  // ── Acciones ───────────────────────────────────────────────────────

  void _clearFieldErrors() {
    final auth = context.read<AuthProvider>();
    if (auth.hasError || auth.fieldErrors.isNotEmpty) {
      auth.clearError();
    }
  }

  /// CI: 11 dígitos (`Validators.ci`) y fecha de nacimiento codificada
  /// plausible — el mismo parser que pre-rellena la fecha en el wizard
  /// (`CarnetParser.birthDateFromCi`; rechaza p. ej. un 30 de febrero).
  String? _validateCi(String? v) {
    final error = Validators.ci(v);
    if (error != null) return error;
    if (CarnetParser.birthDateFromCi(v) == null) {
      return 'Carnet inválido: revisa los 11 dígitos.';
    }
    return null;
  }

  /// Abre el escáner QR del carnet (decisión A1) y rellena el CI; si el
  /// QR trae nombre/apellidos y esos campos están vacíos, también los
  /// rellena. En web (`kIsWeb`) el escáner cae solo a entrada manual.
  Future<void> _scanCarnet() async {
    final data = await Navigator.of(context).push<CarnetData>(
      MaterialPageRoute<CarnetData>(
        builder: (_) => const QrScannerScreen(),
      ),
    );
    if (!mounted || data == null) return;
    setState(() {
      _ciController.text = data.ci;
      if (data.hasName) {
        if (_firstNameController.text.isEmpty &&
            data.firstName?.isNotEmpty == true) {
          _firstNameController.text = data.firstName!;
        }
        if (_lastNameController.text.isEmpty &&
            data.lastName?.isNotEmpty == true) {
          _lastNameController.text = data.lastName!;
        }
      }
    });
    _clearFieldErrors();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_termsAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debes aceptar los términos y condiciones'),
        ),
      );
      return;
    }
    if (_passwordController.text != _confirmController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Las contraseñas no coinciden.')),
      );
      _confirmFocus.requestFocus();
      return;
    }

    final auth = context.read<AuthProvider>();
    final ok = await auth.register(
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
      phone: _phoneController.text.trim(),
      documentNumber: _ciController.text.trim(),
      genre: _genre?.apiValue ?? '',
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Cuenta creada con éxito. Bienvenido a PEDROCARR.')),
      );
      Navigator.pushReplacementNamed(context, Routes.login);
    } else if (auth.error.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.error)),
      );
    }
  }

  Future<void> _handleGoogleRegister() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Registrando cuenta con Google...')),
    );
  }

  void _onTermsTap() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Términos y Condiciones próximamente')),
    );
  }

  void _onPrivacyTap() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Política de Privacidad próximamente')),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              Transform.translate(
                offset: const Offset(0, -24),
                child: _buildSheet(auth),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader,
        border: Border(
          bottom: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      child: CustomPaint(
        painter: _NavyDotGridPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _buildBackButton(),
                  const Spacer(),
                  _buildLogo(),
                  const Spacer(),
                  const SizedBox(width: 44, height: 44),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Crea tu cuenta',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 28 / 22,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Reserva más rápido, guarda pasajeros frecuentes y '
                  'lleva tus boletos QR siempre contigo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    height: 15 / 11,
                    color: AppColors.onSurfaceSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return Material(
      color: AppColors.surfaceInput,
      shape: const CircleBorder(
        side: BorderSide(color: AppColors.outline),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.pop(context),
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            Icons.arrow_back,
            size: 20,
            color: AppColors.onSurface,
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
      child: const PedrocarrLogo(size: 26, color: Colors.white),
    );
  }

  // ── Sheet ──────────────────────────────────────────────────────────

  Widget _buildSheet(AuthProvider auth) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: const Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── 1. First Name ─────────────────────────────────
              _buildRegisterField(
                focusNode: _firstNameFocus,
                icon: Icons.person_outline,
                label: 'NOMBRE',
                controller: _firstNameController,
                validator: Validators.name,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.givenName],
                onChanged: (_) => _clearFieldErrors(),
                onFieldSubmitted: (_) =>
                    FocusScope.of(context).requestFocus(_lastNameFocus),
              ),
              const SizedBox(height: 12),
              // ── 2. Last Name ──────────────────────────────────
              _buildRegisterField(
                focusNode: _lastNameFocus,
                icon: Icons.badge_outlined,
                label: 'APELLIDOS',
                controller: _lastNameController,
                validator: (v) => Validators.name(v, label: 'Los apellidos'),
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.familyName],
                onChanged: (_) => _clearFieldErrors(),
                onFieldSubmitted: (_) =>
                    FocusScope.of(context).requestFocus(_ciFocus),
              ),
              const SizedBox(height: 12),
              // ── 3. Carnet de identidad ────────────────────────
              _buildRegisterField(
                focusNode: _ciFocus,
                icon: Icons.pin_outlined,
                label: 'CARNET DE IDENTIDAD',
                controller: _ciController,
                hintText: '11 dígitos',
                keyboardType: TextInputType.number,
                validator: _validateCi,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _clearFieldErrors(),
                onFieldSubmitted: (_) =>
                    FocusScope.of(context).requestFocus(_phoneFocus),
                suffix: _buildSuffixIconButton(
                  icon: Icons.qr_code_scanner,
                  onTap: _scanCarnet,
                ),
              ),
              const SizedBox(height: 12),
              // ── 4. Teléfono ───────────────────────────────────
              _buildRegisterField(
                focusNode: _phoneFocus,
                icon: Icons.phone_outlined,
                label: 'TELÉFONO',
                controller: _phoneController,
                hintText: '+53 5xxxxxxx',
                keyboardType: TextInputType.phone,
                validator: Validators.cubanPhone,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.telephoneNumber],
                onChanged: (_) => _clearFieldErrors(),
                onFieldSubmitted: (_) =>
                    FocusScope.of(context).requestFocus(_emailFocus),
              ),
              const SizedBox(height: 12),
              // ── 5. Género ─────────────────────────────────────
              _buildGenreField(),
              const SizedBox(height: 12),
              // ── 6. Email ──────────────────────────────────────
              _buildRegisterField(
                focusNode: _emailFocus,
                icon: Icons.mail_outline,
                label: 'CORREO ELECTRÓNICO',
                controller: _emailController,
                hintText: 'alejandro@correo.cu',
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
                errorText: auth.fieldErrors['email'],
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                onChanged: (_) => _clearFieldErrors(),
                onFieldSubmitted: (_) =>
                    FocusScope.of(context).requestFocus(_passwordFocus),
              ),
              const SizedBox(height: 12),
              // ── 7. Password ───────────────────────────────────
              _buildRegisterField(
                focusNode: _passwordFocus,
                icon: Icons.lock_outline,
                label: 'CONTRASEÑA',
                controller: _passwordController,
                hintText: 'Mínimo 8 caracteres',
                obscureText: _obscurePassword,
                validator: Validators.password,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                onChanged: (_) => _clearFieldErrors(),
                onFieldSubmitted: (_) =>
                    FocusScope.of(context).requestFocus(_confirmFocus),
                suffix: _buildSuffixIconButton(
                  icon: _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  onTap: () => setState(
                    () => _obscurePassword = !_obscurePassword,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // ── 8. Repeat Password ────────────────────────────
              _buildRegisterField(
                focusNode: _confirmFocus,
                icon: Icons.lock_reset_outlined,
                label: 'REPETIR CONTRASEÑA',
                controller: _confirmController,
                hintText: 'Repite tu contraseña',
                obscureText: _obscureConfirm,
                validator: (v) =>
                    Validators.confirmPassword(v, _passwordController.text),
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                onChanged: (_) => _clearFieldErrors(),
                onFieldSubmitted: (_) => _submit(),
                suffix: _buildSuffixIconButton(
                  icon: _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  onTap: () => setState(
                    () => _obscureConfirm = !_obscureConfirm,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // ── Terms ─────────────────────────────────────────
              _buildTermsRow(),
              const SizedBox(height: 20),
              // ── CTA Crear cuenta ──────────────────────────────
              _buildCreateButton(auth),
              const SizedBox(height: 16),
              // ── Divider ───────────────────────────────────────
              _buildDivider(),
              const SizedBox(height: 16),
              // ── Google ────────────────────────────────────────
              _buildGoogleButton(auth),
              const SizedBox(height: 24),
              // ── Footer ────────────────────────────────────────
              _buildFooter(auth),
            ],
          ),
        ),
      ),
    );
  }

  // ── Campo estilo "filled" con FocusBuilder optimizado ─────────────

  Widget _buildRegisterField({
    required FocusNode focusNode,
    required IconData icon,
    required String label,
    required TextEditingController controller,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    List<String>? autofillHints,
    String? hintText,
    bool obscureText = false,
    String? errorText,
    Widget? suffix,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onFieldSubmitted,
  }) {
    return Focus(
      focusNode: focusNode,
      child: Builder(
        builder: (context) {
          final hasFocus = Focus.of(context).hasFocus;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasFocus ? AppColors.primary : AppColors.outline,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          height: 14 / 10,
                          color: AppColors.onSurfaceSecondary,
                        ),
                      ),
                      TextFormField(
                        controller: controller,
                        focusNode: focusNode,
                        validator: validator,
                        keyboardType: keyboardType,
                        textInputAction: textInputAction,
                        autofillHints: autofillHints,
                        obscureText: obscureText,
                        onChanged: onChanged,
                        onFieldSubmitted: onFieldSubmitted,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 20 / 14,
                          color: AppColors.onSurface,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          counterText: '',
                          hintText: hintText,
                          hintStyle: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 20 / 14,
                            color: AppColors.onSurfaceSecondary,
                          ),
                          errorStyle: const TextStyle(
                            fontSize: 10,
                            height: 1.2,
                            color: AppColors.danger,
                          ),
                          errorMaxLines: 2,
                          errorText: errorText,
                        ),
                      ),
                    ],
                  ),
                ),
                if (suffix != null) suffix,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSuffixIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 36,
      height: 36,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Icon(
            icon,
            size: 19,
            color: AppColors.onSurfaceSecondary,
          ),
        ),
      ),
    );
  }

  // ── Género (chips, mismo patrón que el paso 2 del wizard) ────────

  Widget _buildGenreField() {
    return FormField<Genre>(
      initialValue: _genre,
      validator: (g) => g == null ? 'El género es obligatorio.' : null,
      builder: (field) {
        Widget chip(Genre g) => ChoiceChip(
              label: Text(g.label),
              selected: field.value == g,
              onSelected: (selected) {
                if (selected) {
                  setState(() => _genre = g);
                  field.didChange(g);
                  _clearFieldErrors();
                }
              },
              selectedColor: AppColors.primary,
              showCheckmark: false,
              labelStyle: TextStyle(
                fontSize: 13,
                color: field.value == g
                    ? AppColors.onSurface
                    : AppColors.onSurfaceSecondary,
                fontWeight:
                    field.value == g ? FontWeight.w600 : FontWeight.w400,
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceInput,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.outline),
              ),
              child: Row(
                children: [
                  const Icon(Icons.wc_outlined,
                      size: 20, color: AppColors.primary),
                  const SizedBox(width: 10),
                  chip(Genre.female),
                  const SizedBox(width: 8),
                  chip(Genre.male),
                ],
              ),
            ),
            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  field.errorText!,
                  style: const TextStyle(
                    fontSize: 10,
                    height: 1.2,
                    color: AppColors.danger,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // ── Términos ───────────────────────────────────────────────────────

  Widget _buildTermsRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: SizedBox(
            width: 20,
            height: 20,
            child: Checkbox(
              value: _termsAccepted,
              onChanged: (v) => setState(() => _termsAccepted = v ?? false),
              activeColor: AppColors.primary,
              checkColor: AppColors.onSurface,
              side: const BorderSide(color: AppColors.outline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                height: 15 / 11,
                color: AppColors.onSurfaceSecondary,
              ),
              children: [
                const TextSpan(text: 'Acepto los '),
                TextSpan(
                  text: 'Términos y Condiciones',
                  style: const TextStyle(
                    color: AppColors.link,
                    fontWeight: FontWeight.w600,
                  ),
                  recognizer: TapGestureRecognizer()..onTap = _onTermsTap,
                ),
                const TextSpan(text: ' y la '),
                TextSpan(
                  text: 'Política de Privacidad',
                  style: const TextStyle(
                    color: AppColors.link,
                    fontWeight: FontWeight.w600,
                  ),
                  recognizer: TapGestureRecognizer()..onTap = _onPrivacyTap,
                ),
                const TextSpan(text: ' de PEDROCARR.'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── CTA ────────────────────────────────────────────────────────────

  Widget _buildCreateButton(AuthProvider auth) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: auth.isLoading ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onSurface,
          disabledBackgroundColor: AppColors.primary.withOpacity(0.5),
          disabledForegroundColor: AppColors.onSurface.withOpacity(0.7),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: auth.isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.onSurface,
                  ),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Text(
                    'Crear cuenta',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 22 / 16,
                      color: AppColors.onSurface,
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(
                    Icons.person_add_alt_1,
                    size: 20,
                    color: AppColors.onSurface,
                  ),
                ],
              ),
      ),
    );
  }

  // ── Divider ────────────────────────────────────────────────────────

  Widget _buildDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.outline, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'o regístrate con',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 16 / 12,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
        ),
        const Expanded(child: Divider(color: AppColors.outline, height: 1)),
      ],
    );
  }

  // ── Google ─────────────────────────────────────────────────────────

  Widget _buildGoogleButton(AuthProvider auth) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: auth.isLoading ? null : _handleGoogleRegister,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surfaceInput,
          foregroundColor: AppColors.onSurface,
          side: const BorderSide(color: AppColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.string(_googleIconSvg, width: 20, height: 20),
            const SizedBox(width: 12),
            const Text(
              'Continuar con Google',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                height: 22 / 16,
                color: AppColors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Footer ─────────────────────────────────────────────────────────

  Widget _buildFooter(AuthProvider auth) {
    return Container(
      padding: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '¿Ya tienes cuenta?',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 18 / 13,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
          const SizedBox(width: 4),
          TextButton(
            onPressed: auth.isLoading ? null : () => Navigator.pop(context),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 0),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: AppColors.link,
            ),
            child: const Text(
              'Inicia sesión',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 18 / 13,
                color: AppColors.link,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Subwidgets ──────────────────────────────────────────────────────────

/// Patrón de puntos del header (radial-gradient CSS del diseño).
class _NavyDotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.06)
      ..style = PaintingStyle.fill;
    const spacing = 16.0;
    const radius = 1.0;
    for (double x = 0; x <= size.width; x += spacing) {
      for (double y = 0; y <= size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}