import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/pedrocarr_wordmark.dart';
import '../../../routes/app_routes.dart';
import '../../providers/auth_provider.dart';

// ─── Layout tokens (compartidos entre widgets) ───────────────────────────────
const double _kSheetOverlap = 24.0;
const double _kSheetRadius = 24.0;
const double _kFieldRadius = 12.0;
const double _kMinTapTarget = 48.0;

/// Inicio de sesión.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  bool _obscurePassword = true;

  // Errores de validación cliente (se muestran externamente para controlar el layout)
  String? _emailError;
  String? _passwordError;

  static const String _heroAsset = 'assets/images/login_hero.jpg';

  static const String _googleIconSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" fill="#4285F4"/>
  <path d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" fill="#34A853"/>
  <path d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93l2.85-2.22.81-.62z" fill="#FBBC05"/>
  <path d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z" fill="#EA4335"/>
</svg>''';

  static const TextStyle _fieldTextStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
    color: AppColors.onSurface,
  );

  @override
  void dispose() {
    // FIX focus_manager: si alguno de nuestros campos sigue enfocado cuando
    // la ruta se desmonta (botón atrás, cierre inesperado, hot reload),
    // suéltalo ANTES de destruir los FocusNode. Si no, el FocusManager
    // conserva una referencia y en el siguiente `_applyFocusChange`
    // notificaría un nodo ya liberado → assert en focus_manager.dart (~1045).
    if (_emailFocus.hasFocus) _emailFocus.unfocus();
    if (_passwordFocus.hasFocus) _passwordFocus.unfocus();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ─── Handlers ──────────────────────────────────────────────────────────────

  void _clearAuthErrorFor(String field) {
    final auth = context.read<AuthProvider>();
    if (auth.fieldErrors.containsKey(field) || auth.hasError) {
      auth.clearError();
    }
  }

  void _onEmailChanged(String value) {
    if (_emailError != null) {
      setState(() => _emailError = Validators.email(value));
    }
    _clearAuthErrorFor('email');
  }

  void _onPasswordChanged(String value) {
    if (_passwordError != null) {
      setState(() => _passwordError = Validators.password(value));
    }
    _clearAuthErrorFor('password');
  }

  void _togglePasswordVisibility() {
    setState(() => _obscurePassword = !_obscurePassword);
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final emailError = Validators.email(email);
    final passwordError = Validators.password(password);
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
    });
    if (emailError != null || passwordError != null) return;

    // FIX focus_manager: suelta el foco ANTES del `await` / navegación.
    // El cambio de foco se aplica en un microtask; si el campo sigue
    // enfocado cuando `pushReplacementNamed` desmonta la pantalla, el
    // FocusNode se destruye con `primaryFocus` aún apuntándole y el
    // FocusManager intenta notificarlo después → assert.
    FocusScope.of(context).unfocus();

    final auth = context.read<AuthProvider>();
    final ok = await auth.login(email, password);
    if (!mounted) return;

    if (ok) {
      Navigator.pushReplacementNamed(context, Routes.home);
      return;
    }

    if (auth.error.isNotEmpty) {
      _showSnack(auth.error);
    } else if (auth.fieldErrors.isEmpty) {
      _showSnack('No pudimos iniciar sesión. Inténtalo de nuevo.');
    }
  }

  Future<void> _handleGoogleLogin() async {
    _showSnack('Inicio de sesión con Google próximamente');
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final media = MediaQuery.of(context);
    final keyboardOpen = media.viewInsets.bottom > 0;
    final bottomInset = media.padding.bottom;

    final rawHero = media.size.height * (keyboardOpen ? 0.22 : 0.34);
    final heroHeight = rawHero.clamp(160.0, 280.0);

    return Scaffold(
      backgroundColor: AppColors.surfaceContainer,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          // Layout simplificado: Stack con hero posicionado arriba y sheet
          // como hijo no posicionado (determina la altura del Stack).
          // Elimina el combo Transform.translate + Positioned filler que
          // dejaba costuras al hacer scroll.
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: heroHeight,
                child: _buildHero(heroHeight),
              ),
              Padding(
                padding: EdgeInsets.only(top: heroHeight - _kSheetOverlap),
                child: _buildSheet(auth, bottomInset),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero(double heroHeight) {
    // El overlay del gradiente debe llegar a `surfaceContainer` puro ANTES
    // de que empiece el solape con la sheet (24 px). Con stops [0, .5, .7]
    // y altura dinámica 60 % del hero, la zona de solape queda 100 % cubierta.
    final overlayHeight = (heroHeight * 0.6).clamp(96.0, 160.0);

    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            _heroAsset,
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            cacheWidth: 720,
            errorBuilder: (context, error, stackTrace) => Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.surfaceHeader,
                    AppColors.surfaceHeader.withOpacity(0.85),
                    AppColors.surfaceContainer,
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: overlayHeight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.surfaceContainer.withOpacity(0),
                  AppColors.surfaceContainer.withOpacity(0.6),
                  AppColors.surfaceContainer,
                ],
                // Puro surfaceContainer desde el 70 % del overlay → el solape
                // de 24 px con la sheet queda totalmente cubierto.
                stops: const [0.0, 0.5, 0.7],
              ),
            ),
          ),
        ),
        Positioned(
          top: 16,
          left: 16,
          right: 16,
          child: Row(children: [_buildBrandBadge()]),
        ),
      ],
    );
  }

  Widget _buildBrandBadge() {
    return Semantics(
      label: 'Pedrocarr',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceHeader.withOpacity(0.9),
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: AppColors.outline.withOpacity(0.8)),
        ),
        child: const PedrocarrWordmark(height: 16),
      ),
    );
  }

  Widget _buildSheet(AuthProvider auth, double bottomInset) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(_kSheetRadius),
        ),
        border: const Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Bienvenido de vuelta',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 28 / 22,
                letterSpacing: -0.3,
                color: AppColors.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Inicia sesión para continuar y gestionar tus viajes.',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                height: 15 / 11,
                color: AppColors.onSurfaceSecondary,
              ),
            ),
            const SizedBox(height: 12),
            AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildEmailField(auth),
                  const SizedBox(height: 8),
                  _buildPasswordSection(auth),
                  const SizedBox(height: 8),
                  _buildLoginButton(auth),
                  const SizedBox(height: 8),
                  _buildDivider(),
                  const SizedBox(height: 8),
                  _buildGoogleButton(auth),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildFooter(auth),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildEmailField(AuthProvider auth) {
    final error = _emailError ?? auth.fieldErrors['email'];
    return AnimatedBuilder(
      animation: _emailFocus,
      builder: (context, _) {
        return _LabeledInput(
          label: 'CORREO ELECTRÓNICO',
          icon: Icons.mail_outline,
          hasFocus: _emailFocus.hasFocus,
          errorText: error,
          field: TextField(
            controller: _emailController,
            focusNode: _emailFocus,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
            autofillHints: const [AutofillHints.email],
            style: _fieldTextStyle,
            decoration: _fieldDecoration(hint: 'carlos.mendoza@pedrocarr.cu'),
            onChanged: _onEmailChanged,
          ),
        );
      },
    );
  }

  Widget _buildPasswordSection(AuthProvider auth) {
    final error = _passwordError ?? auth.fieldErrors['password'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedBuilder(
          animation: _passwordFocus,
          builder: (context, _) {
            return _LabeledInput(
              label: 'CONTRASEÑA',
              icon: Icons.lock_outline,
              hasFocus: _passwordFocus.hasFocus,
              errorText: error,
              field: TextField(
                controller: _passwordController,
                focusNode: _passwordFocus,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _submit(),
                style: _fieldTextStyle,
                decoration: _fieldDecoration(
                  hint: '••••••••••',
                  suffix: _buildPasswordToggle(),
                ),
                onChanged: _onPasswordChanged,
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: auth.isLoading
                ? null
                : () => Navigator.pushNamed(context, Routes.forgotPassword),
            style: TextButton.styleFrom(foregroundColor: AppColors.link),
            child: const Text(
              '¿Olvidaste tu contraseña?',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 16 / 12,
                color: AppColors.link,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Botón de ojo con tamaño EXACTO 48×48.
  Widget _buildPasswordToggle() {
    return GestureDetector(
      onTap: _togglePasswordVisibility,
      behavior: HitTestBehavior.opaque,
      child: Tooltip(
        message: _obscurePassword ? 'Mostrar contraseña' : 'Ocultar contraseña',
        child: Icon(
          _obscurePassword ? Icons.visibility : Icons.visibility_off,
          size: 20,
          color: AppColors.onSurfaceSecondary,
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    Widget? suffix,
  }) {
    return InputDecoration(
      isDense: true,
      contentPadding: EdgeInsets.zero,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      hintText: hint,
      hintStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 20 / 14,
        color: AppColors.onSurfaceSecondary,
      ),
      suffixIcon: suffix,
      suffixIconConstraints: suffix == null ? null : const BoxConstraints(),
    );
  }

  Widget _buildLoginButton(AuthProvider auth) {
    return SizedBox(
      height: _kMinTapTarget,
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
            borderRadius: BorderRadius.circular(_kFieldRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: auth.isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppColors.onSurface),
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Iniciar sesión',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 22 / 16,
                      color: AppColors.onSurface,
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward,
                      size: 20, color: AppColors.onSurface),
                ],
              ),
      ),
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.outline, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'o continúa con',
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

  Widget _buildGoogleButton(AuthProvider auth) {
    // Solo se DESHABILITA mientras carga el login por email; conserva
    // icono + texto (no muestra el spinner del login).
    return SizedBox(
      height: _kMinTapTarget,
      child: OutlinedButton(
        onPressed: auth.isLoading ? null : _handleGoogleLogin,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surfaceInput,
          foregroundColor: AppColors.onSurface,
          disabledForegroundColor: AppColors.onSurface.withOpacity(0.38),
          side: const BorderSide(color: AppColors.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_kFieldRadius),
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

  Widget _buildFooter(AuthProvider auth) {
    return Container(
      padding: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            '¿No tienes una cuenta?',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 18 / 13,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
          const SizedBox(width: 4),
          TextButton(
            onPressed: auth.isLoading
                ? null
                : () => Navigator.pushNamed(context, Routes.register),
            style: TextButton.styleFrom(foregroundColor: AppColors.link),
            child: const Text(
              'Regístrate',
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

/// Contenedor de campo con etiqueta, icono y borde reactivo a foco/error.
/// El error se muestra fuera del [TextField] para poder animar su aparición
/// y evitar el layout shift característico de `InputDecoration.errorText`.
class _LabeledInput extends StatelessWidget {
  const _LabeledInput({
    required this.label,
    required this.icon,
    required this.hasFocus,
    required this.errorText,
    required this.field,
  });

  final String label;
  final IconData icon;
  final bool hasFocus;
  final String? errorText;
  final Widget field;

  @override
  Widget build(BuildContext context) {
    final borderColor = errorText != null
        ? AppColors.danger
        : hasFocus
            ? AppColors.primary
            : AppColors.outline;

    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              borderRadius: BorderRadius.circular(_kFieldRadius),
              border: Border.all(color: borderColor),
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
                      field,
                    ],
                  ),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: errorText == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text(
                      errorText!,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.3,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
