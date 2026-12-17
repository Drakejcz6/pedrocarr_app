import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/pedrocarr_logo.dart';
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';

enum _ResetStep { request, reset }

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final GlobalKey<FormState> _formKeyRequest = GlobalKey<FormState>();
  final GlobalKey<FormState> _formKeyReset = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _newPassController = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();

  final FocusNode _emailFocus = FocusNode();
  final FocusNode _pinFocus = FocusNode();
  final FocusNode _newPassFocus = FocusNode();
  final FocusNode _confirmPassFocus = FocusNode();

  _ResetStep _step = _ResetStep.request;
  bool _obscureNewPass = true;
  bool _obscureConfirmPass = true;
  String _sentEmail = '';

  @override
  void dispose() {
    _emailController.dispose();
    _pinController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    _emailFocus.dispose();
    _pinFocus.dispose();
    _newPassFocus.dispose();
    _confirmPassFocus.dispose();
    super.dispose();
  }

  void _clearFieldErrors() {
    final auth = context.read<AuthProvider>();
    if (auth.hasError || auth.fieldErrors.isNotEmpty) auth.clearError();
  }

  Future<void> _submitRequest() async {
    if (!_formKeyRequest.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final email = _emailController.text.trim();

    final ok = await auth.requestResetCode(email);
    if (!mounted) return;

    if (ok) {
      setState(() {
        _step = _ResetStep.reset;
        _sentEmail = email;
      });
    } else if (auth.error.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(auth.error)));
    }
  }

  Future<void> _submitReset() async {
    if (!_formKeyReset.currentState!.validate()) return;
    if (_newPassController.text != _confirmPassController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Las contraseñas no coinciden.')),
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final ok = await auth.resetPassword(
      _sentEmail,
      _pinController.text.trim(),
      _newPassController.text,
    );

    if (!mounted) return;
    if (ok) {
      // El backend deja la sesión iniciada al validar el PIN (igual que
      // la web oficial): la contraseña quedó actualizada y el usuario
      // entra directamente a la app.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Contraseña actualizada. ¡Bienvenido de nuevo!')),
      );
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(
              context, Routes.home, (_) => false);
        }
      });
    } else if (auth.error.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(auth.error)));
    }
  }

  Future<void> _resendCode() async {
    final auth = context.read<AuthProvider>();
    final ok = await auth.resendResetCode(_sentEmail);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Nuevo código de verificación enviado.'
            : (auth.error.isNotEmpty
                ? auth.error
                : 'No se pudo reenviar el código. Inténtalo de nuevo.')),
      ),
    );
  }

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
            bottom: BorderSide(color: AppColors.outline.withOpacity(0.6))),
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
                'Recuperar contraseña',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 28 / 22,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  _step == _ResetStep.request
                      ? 'Ingresa tu correo electrónico y te enviaremos un código de verificación de 6 dígitos.'
                      : 'Introduce el código recibido y define tu nueva contraseña.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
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
      shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.pop(context),
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.arrow_back, size: 20, color: AppColors.onSurface),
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
        child: _step == _ResetStep.request
            ? _buildRequestStep(auth)
            : _buildResetStep(auth),
      ),
    );
  }

  // ── Paso 1: Solicitar Código ───────────────────────────────────────
  Widget _buildRequestStep(AuthProvider auth) {
    return Form(
      key: _formKeyRequest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outline),
            ),
            child: const Icon(Icons.lock_reset_outlined,
                size: 28, color: AppColors.link),
          ),
          const SizedBox(height: 24),
          _buildFilledField(
            focusNode: _emailFocus,
            icon: Icons.mail_outline,
            label: 'CORREO ELECTRÓNICO',
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            hintText: 'carlos.mendoza@pedrocarr.cu',
            validator: Validators.email,
            errorText: auth.fieldErrors['email'],
            textInputAction: TextInputAction.done,
            onChanged: (_) => _clearFieldErrors(),
            onFieldSubmitted: (_) => _submitRequest(),
          ),
          const SizedBox(height: 20),
          _buildPrimaryButton(
            label: 'Enviar código',
            icon: Icons.send_outlined,
            isLoading: auth.isLoading,
            onPressed: _submitRequest,
          ),
          const SizedBox(height: 32),
          _buildFooterLink(auth),
        ],
      ),
    );
  }

  // ── Paso 2: Restablecer Contraseña ─────────────────────────────────
  Widget _buildResetStep(AuthProvider auth) {
    return Form(
      key: _formKeyReset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner informativo
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.mark_email_read_outlined,
                    size: 18, color: AppColors.link),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Código de 6 dígitos enviado a $_sentEmail',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.onSurfaceTertiary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Campo PIN
          _buildFilledField(
            focusNode: _pinFocus,
            icon: Icons.pin_outlined,
            label: 'CÓDIGO DE VERIFICACIÓN',
            controller: _pinController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6)
            ],
            hintText: '482910',
            validator: (v) =>
                (v == null || v.length != 6) ? 'Ingresa los 6 dígitos' : null,
            errorText: auth.fieldErrors['pin'],
            textInputAction: TextInputAction.next,
            onChanged: (_) => _clearFieldErrors(),
            onFieldSubmitted: (_) =>
                FocusScope.of(context).requestFocus(_newPassFocus),
            letterSpacing: 4.0, // Estilo tabular-nums tracking-widest del HTML
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
          const SizedBox(height: 12),
          // Campo Nueva Contraseña
          _buildFilledField(
            focusNode: _newPassFocus,
            icon: Icons.lock_outline,
            label: 'NUEVA CONTRASEÑA',
            controller: _newPassController,
            obscureText: _obscureNewPass,
            hintText: 'Mínimo 8 caracteres',
            validator: Validators.password,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _clearFieldErrors(),
            onFieldSubmitted: (_) =>
                FocusScope.of(context).requestFocus(_confirmPassFocus),
            suffix: _buildSuffixIcon(
              icon: _obscureNewPass
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              onTap: () => setState(() => _obscureNewPass = !_obscureNewPass),
            ),
          ),
          const SizedBox(height: 12),
          // Campo Confirmar Contraseña
          _buildFilledField(
            focusNode: _confirmPassFocus,
            icon: Icons.verified_user_outlined,
            label: 'CONFIRMAR CONTRASEÑA',
            controller: _confirmPassController,
            obscureText: _obscureConfirmPass,
            hintText: 'Repite la nueva contraseña',
            validator: (v) =>
                Validators.confirmPassword(v, _newPassController.text),
            textInputAction: TextInputAction.done,
            onChanged: (_) => _clearFieldErrors(),
            onFieldSubmitted: (_) => _submitReset(),
            suffix: _buildSuffixIcon(
              icon: _obscureConfirmPass
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              onTap: () =>
                  setState(() => _obscureConfirmPass = !_obscureConfirmPass),
            ),
          ),
          const SizedBox(height: 20),
          _buildPrimaryButton(
            label: 'Restablecer contraseña',
            isLoading: auth.isLoading,
            onPressed: _submitReset,
          ),
          const SizedBox(height: 12),
          // Enlace reenviar código
          Center(
            child: TextButton(
              onPressed: auth.isLoading ? null : _resendCode,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 8),
                foregroundColor: AppColors.link,
              ),
              child: const Text(
                '¿No recibiste el código? Reenviar',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildFooterLink(auth),
        ],
      ),
    );
  }

  // ── Widgets Reutilizables ──────────────────────────────────────────

  Widget _buildFilledField({
    required FocusNode focusNode,
    required IconData icon,
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? hintText,
    String? Function(String?)? validator,
    String? errorText,
    TextInputAction? textInputAction,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onFieldSubmitted,
    bool obscureText = false,
    Widget? suffix,
    double letterSpacing = 0.0,
    FontWeight fontWeight = FontWeight.w600,
    double fontSize = 14,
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
                  color: hasFocus ? AppColors.primary : AppColors.outline),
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
                        keyboardType: keyboardType,
                        inputFormatters: inputFormatters,
                        obscureText: obscureText,
                        validator: validator,
                        textInputAction: textInputAction,
                        onChanged: onChanged,
                        onFieldSubmitted: onFieldSubmitted,
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: fontWeight,
                          height: 20 / fontSize,
                          color: AppColors.onSurface,
                          letterSpacing: letterSpacing,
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
                            fontSize: fontSize,
                            fontWeight: fontWeight,
                            color: AppColors.onSurfaceSecondary,
                            letterSpacing: letterSpacing,
                          ),
                          errorStyle: const TextStyle(
                              fontSize: 10,
                              height: 1.2,
                              color: AppColors.danger),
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

  Widget _buildSuffixIcon(
      {required IconData icon, required VoidCallback onTap}) {
    return SizedBox(
      width: 36,
      height: 36,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Icon(icon, size: 19, color: AppColors.onSurfaceSecondary),
        ),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    IconData? icon,
    required bool isLoading,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onSurface,
          disabledBackgroundColor: AppColors.primary.withOpacity(0.5),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppColors.onSurface),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                  if (icon != null) ...[
                    const SizedBox(width: 8),
                    Icon(icon, size: 20),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _buildFooterLink(AuthProvider auth) {
    return Container(
      padding: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        border:
            Border(top: BorderSide(color: AppColors.outline.withOpacity(0.6))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            '¿Recordaste tu contraseña?',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(width: 4),
          TextButton(
            onPressed: auth.isLoading
                ? null
                : () => Navigator.pushReplacementNamed(context, Routes.login),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 0),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: AppColors.link,
            ),
            child: const Text(
              'Inicia sesión',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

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
