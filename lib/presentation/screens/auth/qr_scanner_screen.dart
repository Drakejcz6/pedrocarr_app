import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/utils/carnet_parser.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/primary_button.dart';

/// Escáner del QR del carnet cubano.
///
/// **Modos de operación:**
/// - **Móvil (Android/iOS):** Cámara activa con detección en tiempo real,
///   linterna, y opción de entrada manual como fallback.
/// - **Web:** Entrada manual directa (la cámara no está disponible por
///   restricciones del navegador y CORS).
///
/// **Retorno:** Hace `pop` devolviendo un [CarnetData] a la pantalla
/// que lo abrió. El callback [onScanned] es invocado antes del pop para
/// permitir procesamiento adicional sin romper la navegación.
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key, this.onScanned});

  /// Callback opcional invocado con los datos escaneados ANTES del pop.
  final void Function(CarnetData data)? onScanned;

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen>
    with WidgetsBindingObserver {
  MobileScannerController? _controller;
  bool _permissionGranted = false;
  bool _cameraAvailable = false;
  bool _torchOn = false;
  bool _isDisposed = false;
  PermissionOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    if (kIsWeb) {
      // En web no hay cámara: modo manual directo.
      _cameraAvailable = false;
    } else {
      _requestPermission();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _disposeController();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pausa la cámara cuando la app está en background (ahorra batería)
    if (kIsWeb) return;
    if (_controller == null) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _controller?.stop();
    } else if (state == AppLifecycleState.resumed && _permissionGranted) {
      _controller?.start();
    }
  }

  void _disposeController() {
    final controller = _controller;
    if (controller != null) {
      _controller = null;
      controller.dispose();
    }
  }

  Future<void> _requestPermission() async {
    final outcome = await PermissionService.instance.requestCamera();
    if (_isDisposed || !mounted) return;

    if (outcome != PermissionOutcome.granted) {
      setState(() {
        _outcome = outcome;
        _permissionGranted = false;
      });
      return;
    }

    await _initializeController();
  }

  Future<void> _initializeController() async {
    try {
      // Dispose del controlador anterior si existe
      _disposeController();

      final controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
        autoStart: true,
      );

      if (_isDisposed) {
        controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _permissionGranted = true;
        _cameraAvailable = true;
        _outcome = null;
      });
    } catch (e) {
      // Sin cámara utilizable: cae a modo manual.
      if (mounted) {
        setState(() => _cameraAvailable = false);
      }
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isDisposed) return;

    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final value = barcodes.first.rawValue;
    if (value == null || value.trim().isEmpty) return;

    final data = CarnetParser.parse(value);
    if (data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('QR no reconocido. Apunta al reverso del carné.'),
          backgroundColor: AppColors.surfaceHeader,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      );
      return;
    }

    // Feedback háptico al escanear exitosamente
    HapticFeedback.mediumImpact();

    // Parar la cámara antes de navegar (evita frames duplicados)
    _controller?.stop();

    // Invocar callback (si existe) ANTES del pop.
    // El callback es informativo: no debe cerrar la pantalla.
    widget.onScanned?.call(data);

    if (!mounted) return;
    Navigator.of(context).pop(data);
  }

  Future<void> _toggleTorch() async {
    final controller = _controller;
    if (controller == null || _isDisposed) return;

    try {
      await controller.toggleTorch();
      if (!mounted || _isDisposed) return;
      setState(() => _torchOn = !_torchOn);
    } catch (_) {
      if (mounted && !_isDisposed) {
        setState(() => _torchOn = false);
      }
    }
  }

  Future<void> _openSettings() async {
    final opened = await PermissionService.instance.openSettings();
    if (!mounted || _isDisposed) return;

    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('No se pudieron abrir los ajustes del sistema.'),
          backgroundColor: AppColors.surfaceHeader,
        ),
      );
    }
  }

  Future<void> _showManualDialog() async {
    final ciController = TextEditingController();
    final firstNameController = TextEditingController();
    final lastNameController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final data = await showDialog<CarnetData>(
      context: context,
      builder: (dialogContext) => _ManualInputDialog(
        formKey: formKey,
        ciController: ciController,
        firstNameController: firstNameController,
        lastNameController: lastNameController,
      ),
    );

    ciController.dispose();
    firstNameController.dispose();
    lastNameController.dispose();

    if (data == null || _isDisposed || !mounted) return;

    HapticFeedback.selectionClick();
    widget.onScanned?.call(data);

    if (mounted) Navigator.of(context).pop(data);
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isWebMode = kIsWeb;
    final isCameraMode =
        _cameraAvailable && _permissionGranted && _controller != null;
    final isPermissionDenied =
        _outcome != null && _outcome != PermissionOutcome.granted;

    Widget body;
    String title;

    if (isWebMode || (!isCameraMode && !isPermissionDenied)) {
      body = _buildManualMode();
      title = 'Carné de identidad';
    } else if (isCameraMode) {
      body = _buildCameraView();
      title = 'Escanear carné (QR)';
    } else {
      body = _buildPermissionView();
      title = 'Permiso de cámara';
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppColors.surfaceHeader,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.onSurface),
        titleTextStyle: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.onSurface,
        ),
      ),
      body: body,
    );
  }

  // ── Vista: Cámara ─────────────────────────────────────────────────

  Widget _buildCameraView() {
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              _buildCameraPreview(),
              _buildScanOverlay(),
              _buildTopInstructions(),
            ],
          ),
        ),
        _buildBottomControls(),
      ],
    );
  }

  Widget _buildCameraPreview() {
    final controller = _controller;
    if (controller == null) {
      return const ColoredBox(color: Colors.black);
    }

    return MobileScanner(
      controller: controller,
      onDetect: _onDetect,
      errorBuilder: (context, error, child) => _buildCameraError(error),
    );
  }

  Widget _buildCameraError(MobileScannerException error) {
    return Container(
      color: AppColors.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                size: 64,
                color: AppColors.link,
              ),
              const SizedBox(height: AppSpacing.lg),
              const Text(
                'No se pudo acceder a la cámara',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                error.errorDetails?.message ?? 'Error desconocido',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.onSurfaceSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: 'Escribir el carné a mano',
                icon: Icons.edit_note_outlined,
                onPressed: _showManualDialog,
                expanded: false,
                height: 44,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScanOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: AppColors.primary, width: 2),
                  ),
                ),
              ),
              _buildCorner(Alignment.topLeft),
              _buildCorner(Alignment.topRight),
              _buildCorner(Alignment.bottomLeft),
              _buildCorner(Alignment.bottomRight),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCorner(Alignment alignment) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
    );
  }

  Widget _buildTopInstructions() {
    return Positioned(
      top: 16,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceHeader.withOpacity(0.9),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.outline.withOpacity(0.6)),
        ),
        child: const Text(
          'Apunta al QR del reverso de tu carné',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.onSurface,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.surfaceHeader,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _buildCircleIconButton(
              icon: _torchOn ? Icons.flash_off : Icons.flash_on,
              label: 'Linterna',
              onTap: _toggleTorch,
              active: _torchOn,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _showManualDialog,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surfaceInput,
                    foregroundColor: AppColors.onSurface,
                    side: const BorderSide(color: AppColors.outline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                  icon: const Icon(Icons.edit_note_outlined, size: 18),
                  label: const Text(
                    'Escribir a mano',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCircleIconButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: active
              ? AppColors.primary.withOpacity(0.2)
              : AppColors.surfaceInput,
          shape: const CircleBorder(
            side: BorderSide(color: AppColors.outline),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(
                icon,
                size: 22,
                color:
                    active ? AppColors.primary : AppColors.onSurfaceSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.onSurfaceSecondary,
          ),
        ),
      ],
    );
  }

  // ── Vista: Permisos ───────────────────────────────────────────────

  Widget _buildPermissionView() {
    final isPermanentlyDenied = _outcome == PermissionOutcome.permanentlyDenied;
    final isTemporary = _outcome == null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isTemporary ? Icons.hourglass_empty : Icons.camera_alt_outlined,
                size: 44,
                color: AppColors.link,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              isTemporary
                  ? 'Solicitando permiso de cámara...'
                  : _permissionMessage(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (!isTemporary)
              Text(
                isPermanentlyDenied
                    ? 'Activa el permiso en los ajustes del sistema para escanear el carné.'
                    : 'Necesitamos acceso a la cámara para leer el QR del reverso de tu carné.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.onSurfaceSecondary,
                  height: 1.5,
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
            if (!isTemporary)
              PrimaryButton(
                label: isPermanentlyDenied ? 'Abrir ajustes' : 'Reintentar',
                icon: isPermanentlyDenied
                    ? Icons.settings_outlined
                    : Icons.refresh,
                onPressed:
                    isPermanentlyDenied ? _openSettings : _requestPermission,
                expanded: false,
                height: 44,
              ),
            if (!isTemporary) const SizedBox(height: AppSpacing.md),
            if (!isTemporary)
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: _showManualDialog,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surfaceInput,
                    foregroundColor: AppColors.onSurface,
                    side: const BorderSide(color: AppColors.outline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                  ),
                  icon: const Icon(Icons.edit_note_outlined, size: 18),
                  label: const Text(
                    'Escribir el carné a mano',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _permissionMessage() {
    switch (_outcome) {
      case PermissionOutcome.denied:
        return 'Permiso de cámara denegado';
      case PermissionOutcome.permanentlyDenied:
        return 'Permiso bloqueado permanentemente';
      case PermissionOutcome.restricted:
        return 'Cámara restringida en este dispositivo';
      default:
        return 'Se requiere permiso de cámara';
    }
  }

  // ── Vista: Modo Manual (Web + Fallback) ───────────────────────────

  Widget _buildManualMode() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.xl),
          Container(
            width: 88,
            height: 88,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.badge_outlined,
              size: 44,
              color: AppColors.link,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const Text(
            'Carné de identidad',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            kIsWeb
                ? 'En la versión web ingresa los datos manualmente.'
                : 'Ingresa los datos de tu carné manualmente.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.onSurfaceSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          _buildManualForm(),
        ],
      ),
    );
  }

  Widget _buildManualForm() {
    final ciController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStyledField(
            icon: Icons.credit_card_outlined,
            label: 'CARNET DE IDENTIDAD',
            controller: ciController,
            hint: '11 dígitos',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: Validators.ci,
            maxLength: 11,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) {
              if (formKey.currentState!.validate()) {
                _submitManual(ciController.text.trim(), formKey);
              }
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Confirmar carné',
            icon: Icons.check_circle_outline,
            onPressed: () {
              if (formKey.currentState!.validate()) {
                _submitManual(ciController.text.trim(), formKey);
              }
            },
            height: 52,
          ),
        ],
      ),
    );
  }

  void _submitManual(String ci, GlobalKey<FormState> formKey) {
    final data = CarnetData(ci: ci);
    HapticFeedback.selectionClick();
    widget.onScanned?.call(data);
    if (mounted) Navigator.of(context).pop(data);
  }

  Widget _buildStyledField({
    required IconData icon,
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    int? maxLength,
    TextInputAction? textInputAction,
    ValueChanged<String>? onFieldSubmitted,
  }) {
    return Focus(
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
                        keyboardType: keyboardType,
                        inputFormatters: inputFormatters,
                        validator: validator,
                        maxLength: maxLength,
                        textInputAction: textInputAction,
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
                          hintText: hint,
                          hintStyle: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onSurfaceSecondary,
                          ),
                          errorStyle: const TextStyle(
                            fontSize: 10,
                            height: 1.2,
                            color: AppColors.danger,
                          ),
                          errorMaxLines: 2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Subwidget: Diálogo de entrada manual avanzada ──────────────────────

class _ManualInputDialog extends StatefulWidget {
  const _ManualInputDialog({
    required this.formKey,
    required this.ciController,
    required this.firstNameController,
    required this.lastNameController,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController ciController;
  final TextEditingController firstNameController;
  final TextEditingController lastNameController;

  @override
  State<_ManualInputDialog> createState() => _ManualInputDialogState();
}

class _ManualInputDialogState extends State<_ManualInputDialog> {
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      title: const Row(
        children: [
          Icon(Icons.edit_note, color: AppColors.primary, size: 22),
          SizedBox(width: 8),
          Text(
            'Carné manual',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
      content: Form(
        key: widget.formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogField(
              icon: Icons.credit_card_outlined,
              label: 'Número de carnet',
              controller: widget.ciController,
              hint: '11 dígitos',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: Validators.ci,
              maxLength: 11,
            ),
            const SizedBox(height: 12),
            _dialogField(
              icon: Icons.person_outline,
              label: 'Nombres (opcional)',
              controller: widget.firstNameController,
              hint: 'Ej: Alejandro',
            ),
            const SizedBox(height: 12),
            _dialogField(
              icon: Icons.badge_outlined,
              label: 'Apellidos (opcional)',
              controller: widget.lastNameController,
              hint: 'Ej: Pérez García',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: AppColors.onSurfaceSecondary),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            if (widget.formKey.currentState!.validate()) {
              final ci = widget.ciController.text.trim();
              final first = widget.firstNameController.text.trim();
              final last = widget.lastNameController.text.trim();

              Navigator.of(context).pop(
                CarnetData(
                  ci: ci,
                  firstName: first.isEmpty ? null : first,
                  lastName: last.isEmpty ? null : last,
                ),
              );
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.onSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
          child: const Text('Aceptar'),
        ),
      ],
    );
  }

  Widget _dialogField({
    required IconData icon,
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    int? maxLength,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: AppColors.onSurfaceSecondary,
                  ),
                ),
                TextFormField(
                  controller: controller,
                  keyboardType: keyboardType,
                  inputFormatters: inputFormatters,
                  validator: validator,
                  maxLength: maxLength,
                  style: const TextStyle(
                    fontSize: 14,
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
                    hintText: hint,
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: AppColors.onSurfaceSecondary,
                    ),
                    errorStyle: const TextStyle(
                      fontSize: 10,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Variante de botón soportada por [PrimaryButton].
///
/// Si tu [PrimaryButton] no tiene esta prop, puedes añadirla o ignorarla.
enum ButtonVariant { filled, outlined }
