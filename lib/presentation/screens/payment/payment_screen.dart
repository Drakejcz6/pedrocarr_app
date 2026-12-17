import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/price_tag.dart';
import '../../../data/models/payment_method_model.dart';
import '../../../data/models/reservation_model.dart';
import '../../../routes/app_routes.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/payment_provider.dart';
import '../../providers/reservation_provider.dart';
import '../../../data/services/currency_config_service.dart';
import '../../widgets/transfermovil_qr_sheet.dart';
import 'bidaiondo_web_screen.dart';

/// Pantalla de pago de una reserva: multi-moneda.
///
/// - **CUP → Transfermóvil/EnZona**: flujo nativo con QR o deep link
/// - **EUR/USD → Bidaiondo**: checkout web seguro con sondeo automático
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.reservation});

  final ReservationModel reservation;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool _transfermovilFlow = false;
  bool _navigatedToVoucher = false;
  bool _termsAccepted = false;
  String _selectedChannel = 'transfermovil';

  @override
  void initState() {
    super.initState();
    final reservation = widget.reservation;
    if (CurrencyConfigService.isInternationalCurrency(reservation.currency)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<PaymentProvider>().loadBidaiondoMethods(
                amount: reservation.totalAmount,
                moneda: reservation.currency,
              );
        }
      });
    }
  }

  // ── Acciones ───────────────────────────────────────────────────

  Future<void> _startPayment() async {
    _transfermovilFlow = false;
    final paymentProvider = context.read<PaymentProvider>();
    final ok = await paymentProvider.startPayment(widget.reservation);
    if (ok && mounted) await _maybeOpenGateway(paymentProvider);
  }

  Future<void> _startPaymentWithMethod(String method) async {
    _transfermovilFlow = false;
    final paymentProvider = context.read<PaymentProvider>();
    paymentProvider.selectMethod(method);
    final ok = await paymentProvider.startPayment(
      widget.reservation,
      paymentMethod: method,
    );
    if (!ok || !mounted) return;
    // Billeteras cubanas (EnZona): el backend devuelve su propio QR.
    if (paymentProvider.payment?.hasServerQr ?? false) {
      _transfermovilFlow = true;
      _showTransfermovilQrSheet(title: 'Pago con EnZona');
      return;
    }
    await _maybeOpenGateway(paymentProvider);
  }

  Future<void> _startTransfermovilPayment() async {
    _transfermovilFlow = true;
    final ok = await context
        .read<PaymentProvider>()
        .prepareTransfermovilPayment(widget.reservation);
    if (ok && mounted) _showTransfermovilQrSheet();
  }

  void _showTransfermovilQrSheet({String title = 'Pago por Transfermóvil'}) {
    final paymentProvider = context.read<PaymentProvider>();
    final pending = paymentProvider.transfermovilPending;
    if (pending == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => TransfermovilQrSheet(
        pending: pending,
        title: title,
        serverQrBase64: paymentProvider.payment?.qrBase64 ?? '',
        onViewReservations: () {
          Navigator.of(sheetContext).pop();
          _viewReservations();
        },
      ),
    );
  }

  void _cancelTransfermovil() {
    _transfermovilFlow = false;
    context.read<PaymentProvider>().reset();
  }

  Future<void> _copyReference(String reference) async {
    await Clipboard.setData(ClipboardData(text: reference));
    if (mounted) showAppToast(context, 'Referencia copiada');
  }

  Future<void> _maybeOpenGateway(PaymentProvider paymentProvider) async {
    final payment = paymentProvider.payment;
    if (!paymentProvider.awaitingGateway || payment == null) return;
    if (!payment.needsWebView) return;

    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => BidaiondoWebScreen(
          actionUrl: payment.url,
          formHtml: payment.formHtml,
          amountLabel: reservationTotalLabel(paymentProvider),
        ),
      ),
    );
    if (mounted) paymentProvider.onGatewayReturn();
  }

  String reservationTotalLabel(PaymentProvider provider) {
    final amount = widget.reservation.totalAmount.toStringAsFixed(
        widget.reservation.totalAmount.truncateToDouble() ==
                widget.reservation.totalAmount
            ? 0
            : 2);
    return '$amount ${provider.currency.isEmpty ? widget.reservation.currency : provider.currency}';
  }

  Future<void> _retryPayment() async {
    _transfermovilFlow = false;
    final paymentProvider = context.read<PaymentProvider>();
    paymentProvider.reset();
    final ok = await paymentProvider.startPayment(widget.reservation);
    if (ok && mounted) await _maybeOpenGateway(paymentProvider);
  }

  Future<void> _verifyNow() async {
    await context.read<PaymentProvider>().checkNow();
  }

  Future<void> _viewReservations() async {
    await context.read<ReservationProvider>().refreshReservations();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, Routes.home, (_) => false);
  }

  void _showTermsSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => _TermsSheet(),
    );
  }

  void _showPaymentInfoSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => _PaymentInfoSheet(),
    );
  }

  void _showPayLaterDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => _PayLaterDialog(
        onConfirm: () {
          Navigator.of(ctx).pop();
          _viewReservations();
        },
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final paymentProvider = context.watch<PaymentProvider>();
    final isOnline = context.read<AppDataProvider>().isOnline;
    final theme = Theme.of(context);

    // Cuando el pago se confirma, reemplaza el PaymentScreen por el
    // VoucherScreen (confirmación completa con todos los datos del
    // viaje, pasajeros, equipaje y acciones de descarga).
    //
    // - `_navigatedToVoucher` evita navegaciones duplicadas si el build
    //   se ejecuta varias veces entre la confirmación y el post-frame.
    // - `addPostFrameCallback` asegura que no navegamos a mitad del
    //   build (Navigator lanza si se usa durante el build).
    // - `pushReplacementNamed` sustituye PaymentScreen por VoucherScreen
    //   en la pila: el usuario no vuelve a la pantalla de pago si pulsa
    //   "atrás" desde el voucher.
    if (paymentProvider.isConfirmed && !_navigatedToVoucher) {
      _navigatedToVoucher = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed(
          Routes.voucher,
          arguments: widget.reservation,
        );
      });
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header Navy con contexto ───────────────────────────
            _buildHeader(paymentProvider),

            // ── Contenido principal ────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildStatusCard(paymentProvider, theme),
                    if (!isOnline) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildOfflineBanner(theme),
                    ],
                  ],
                ),
              ),
            ),

            // ── Footer sticky con CTA ──────────────────────────────
            // Mientras se navega al voucher, el footer sigue visible
            // (el `_buildConfirmedCard` se renderiza en el scroll un
            // instante antes de la transición). No hay problema porque
            // `pushReplacementNamed` es rápido (< 1 frame).
            _buildStickyFooter(paymentProvider),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(PaymentProvider paymentProvider) {
    final reservation = widget.reservation;
    final departure = reservation.departure;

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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            children: [
              // Top bar
              Row(
                children: [
                  _buildCircleButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  _buildLogo(),
                  const Spacer(),
                  _buildCircleButton(
                    icon: Icons.info_outline,
                    onTap: _showPaymentInfoSheet,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Title
              const Text(
                'Pago',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              // Trip context strip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.directions_bus,
                        size: 16, color: AppColors.link),
                    const SizedBox(width: 4),
                    Text(
                      reservation.code.isNotEmpty ? reservation.code : '----',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: AppColors.link,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('·',
                        style: TextStyle(color: AppColors.onSurfaceSecondary)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${reservation.originName} → ${reservation.destinationName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.onSurfaceTertiary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (departure != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainer,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: Border.all(color: AppColors.outline),
                        ),
                        child: Text(
                          DateFormatter.shortDate(departure),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.onSurfaceTertiary,
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    Text(
                      '${reservation.passengersCount} pasajero${reservation.passengersCount == 1 ? '' : 's'}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Progress bar
              _buildProgressBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.surfaceInput,
      shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 20, color: AppColors.onSurface),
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
      child: const Icon(Icons.directions_bus, size: 26, color: Colors.white),
    );
  }

  Widget _buildProgressBar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Paso 5 de 5',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AppColors.onSurfaceSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: List.generate(5, (i) {
            return Expanded(
              child: Container(
                height: 6,
                margin: EdgeInsets.only(right: i < 4 ? 4 : 0),
                decoration: BoxDecoration(
                  color: i < 4 ? AppColors.primary : AppColors.link,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildStatusCard(PaymentProvider paymentProvider, ThemeData theme) {
    if (paymentProvider.isInitializing) {
      return _buildConnectingCard(theme);
    }
    if (paymentProvider.isConfirmed) {
      return _buildConfirmedCard(theme);
    }
    if (paymentProvider.isRejected || paymentProvider.isCancelled) {
      return _buildRejectedCard(theme);
    }
    if (paymentProvider.error.isNotEmpty &&
        paymentProvider.payment == null &&
        paymentProvider.transfermovilPending == null) {
      return _buildErrorCard(theme, paymentProvider);
    }
    if (paymentProvider.transfermovilPending != null) {
      return _buildTransfermovilCard(theme);
    }
    if (paymentProvider.timedOut) {
      return _buildTimedOutCard(theme);
    }
    if (paymentProvider.isPolling) {
      return _buildWaitingCard(theme, paymentProvider);
    }
    return _buildPaymentSelection(theme, paymentProvider);
  }

  Widget _buildPaymentSelection(
      ThemeData theme, PaymentProvider paymentProvider) {
    final reservation = widget.reservation;
    final isInternational =
        CurrencyConfigService.isInternationalCurrency(reservation.currency);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Summary card
        _buildSummaryCard(theme),
        const SizedBox(height: AppSpacing.md),

        // Payment methods
        if (!isInternational) ...[
          _buildCupPaymentMethods(theme, paymentProvider),
        ] else ...[
          _buildInternationalPaymentMethods(theme, paymentProvider),
        ],
        const SizedBox(height: AppSpacing.md),

        // Terms checkbox
        _buildTermsCheckbox(theme),
      ],
    );
  }

  Widget _buildSummaryCard(ThemeData theme) {
    final reservation = widget.reservation;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Passenger breakdown (simplified)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Adulto',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.onSurfaceTertiary,
                ),
              ),
              Text(
                '${reservation.totalAmount.toStringAsFixed(0)} ${reservation.currency}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(height: 1, color: AppColors.outline),
          const SizedBox(height: AppSpacing.sm),
          // Total
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Total a pagar',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${reservation.totalAmount.toStringAsFixed(0)} ${reservation.currency}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Precios en ${reservation.currency} · incluye equipaje',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.onSurfaceSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCupPaymentMethods(
      ThemeData theme, PaymentProvider paymentProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Método de pago',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),
        // Transfermóvil
        _PaymentChannelCard(
          icon: Icons.qr_code_scanner,
          label: 'Transfermóvil',
          description:
              'Escanea el código QR desde la app Transfermóvil · Pago en Línea',
          selected: _selectedChannel == 'transfermovil',
          recommended: true,
          onTap: () => setState(() => _selectedChannel = 'transfermovil'),
        ),
        const SizedBox(height: AppSpacing.md),
        // EnZona
        _PaymentChannelCard(
          icon: Icons.account_balance_wallet_outlined,
          label: 'EnZona',
          description: 'Billetera electrónica EnZona · Pago nacional',
          selected: _selectedChannel == 'enzona',
          onTap: () => setState(() => _selectedChannel = 'enzona'),
        ),
        if (paymentProvider.canUseTransfermovil) ...[
          const SizedBox(height: AppSpacing.md),
          // come2pay (browser)
          _PaymentChannelCard(
            icon: Icons.open_in_browser_outlined,
            label: 'come2pay',
            description: 'Pago seguro en el navegador web',
            selected: _selectedChannel == 'come2pay',
            onTap: () => setState(() => _selectedChannel = 'come2pay'),
          ),
        ],
      ],
    );
  }

  Widget _buildInternationalPaymentMethods(
      ThemeData theme, PaymentProvider paymentProvider) {
    final cards = paymentProvider.bidaiondoCards;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Método de pago',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Elige cómo pagar con la pasarela Bidaiondo (Visa, Mastercard, Bizum, PayPal…)',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: AppColors.onSurfaceSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        if (paymentProvider.isLoadingMethods)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
          )
        else if (cards.isEmpty)
          Text(
            'No pudimos cargar los métodos para este importe. Verifica tu conexión.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          )
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final method in cards)
                _MethodChip(
                  label: method.label,
                  selected: paymentProvider.selectedMethod == method.apiValue,
                  onTap: () => paymentProvider.selectMethod(method.apiValue),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildTermsCheckbox(ThemeData theme) {
    return InkWell(
      onTap: () => setState(() => _termsAccepted = !_termsAccepted),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: _termsAccepted
                      ? AppColors.primary
                      : AppColors.surfaceInput,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color:
                        _termsAccepted ? AppColors.primary : AppColors.outline,
                    width: 1.5,
                  ),
                ),
                child: _termsAccepted
                    ? const Icon(Icons.check,
                        size: 14, color: AppColors.onSurface)
                    : null,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: RichText(
                text: TextSpan(
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.onSurfaceSecondary),
                  children: [
                    const TextSpan(text: 'He leído y acepto los '),
                    TextSpan(
                      text: 'Términos y Condiciones',
                      style: const TextStyle(
                        color: AppColors.link,
                        fontWeight: FontWeight.w600,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = _showTermsSheet,
                    ),
                    const TextSpan(text: ' definidos por la Empresa.'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickyFooter(PaymentProvider paymentProvider) {
    final reservation = widget.reservation;
    final isInternational =
        CurrencyConfigService.isInternationalCurrency(reservation.currency);
    final amountLabel =
        '${reservation.totalAmount.toStringAsFixed(0)} ${reservation.currency}';

    String ctaLabel;
    VoidCallback? ctaAction;

    if (isInternational) {
      ctaLabel = paymentProvider.selectedMethod.isEmpty
          ? 'Selecciona un método de pago'
          : 'Pagar con ${_labelOf(paymentProvider.selectedMethod, paymentProvider.bidaiondoCards)} · $amountLabel';
      ctaAction = paymentProvider.selectedMethod.isEmpty || !_termsAccepted
          ? null
          : () => _startPaymentWithMethod(paymentProvider.selectedMethod);
    } else {
      if (_selectedChannel == 'transfermovil') {
        ctaLabel = 'Pagar por Transfermóvil · $amountLabel';
        ctaAction = !_termsAccepted ? null : _startTransfermovilPayment;
      } else if (_selectedChannel == 'enzona') {
        ctaLabel = 'Pagar con EnZona · $amountLabel';
        ctaAction =
            !_termsAccepted ? null : () => _startPaymentWithMethod('enzona');
      } else {
        ctaLabel = 'Pagar con come2pay · $amountLabel';
        ctaAction = !_termsAccepted ? null : _startPayment;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.md,
        bottom: MediaQuery.of(context).padding.bottom + AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: ctaAction,
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    _termsAccepted ? AppColors.primary : AppColors.surfaceInput,
                foregroundColor: _termsAccepted
                    ? AppColors.onSurface
                    : AppColors.onSurfaceSecondary,
                disabledBackgroundColor: AppColors.surfaceInput,
                disabledForegroundColor: AppColors.onSurfaceSecondary,
                elevation: _termsAccepted ? 4 : 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_outline, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    ctaLabel,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _showPayLaterDialog,
            icon: const Icon(Icons.schedule, size: 16),
            label: const Text('Reservar sin pagar'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onSurfaceSecondary,
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  String _labelOf(String apiValue, List<PaymentMethodModel> cards) {
    for (final c in cards) {
      if (c.apiValue == apiValue) return c.label;
    }
    return 'la pasarela';
  }

  Widget _buildOfflineBanner(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0x1FF59E0B),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined,
              size: 16, color: Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Necesitas conexión a internet para pagar.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: const Color(0xFFFCD34D)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectingCard(ThemeData theme) {
    final gatewayLabel = _transfermovilFlow
        ? 'Transfermóvil'
        : (context.read<PaymentProvider>().isInternational
            ? 'la pasarela Bidaiondo'
            : 'come2pay');
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          const LinearProgressIndicator(
            minHeight: 4,
            color: AppColors.primary,
            backgroundColor: AppColors.surfaceInput,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Conectando con $gatewayLabel...',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmedCard(ThemeData theme) {
    final reservation = widget.reservation;

    // Tarjeta TRANSITORIA: solo se renderiza durante el frame previo a
    // la navegación al VoucherScreen (ver `build()` → post-frame callback).
    //
    // Alineada visualmente con el hero del voucher (`_VoucherStatus.payed`):
    //   - check circular 88 px verde con glow (idéntico)
    //   - título "¡Felicidades!" (idéntico)
    //   - subtítulo "Pago confirmado · Transfermóvil" (idéntico)
    // → la transición al voucher es visualmente continua, sin cambio
    //   perceptible de layout.
    //
    // El spinner inferior indica que el comprobante se está preparando;
    // desaparece en cuanto `pushReplacementNamed` sustituye la pantalla.
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          // Check circular verde con glow (paridad con el hero del voucher)
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF22A45D).withOpacity(0.35),
                  blurRadius: 28,
                ),
              ],
            ),
            child: const Icon(
              Icons.check,
              size: 42,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            '¡Felicidades!',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Pago confirmado · Transfermóvil',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceTertiary),
          ),
          const SizedBox(height: AppSpacing.lg),
          PriceTag(
            amount: reservation.totalAmount,
            currency: reservation.currency,
            large: true,
          ),
          const SizedBox(height: AppSpacing.lg),
          // Spinner de transición: indica que el voucher se está preparando.
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.onSurfaceSecondary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Preparando tu comprobante…',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.onSurfaceSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRejectedCard(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          const Icon(Icons.cancel_outlined, size: 64, color: AppColors.danger),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Pago rechazado',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No se pudo completar el pago. Puedes intentarlo de nuevo.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Intentar de nuevo',
            icon: Icons.refresh,
            onPressed: _retryPayment,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(ThemeData theme, PaymentProvider paymentProvider) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline, color: AppColors.danger),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  paymentProvider.error,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Reintentar',
            icon: Icons.refresh,
            onPressed:
                _transfermovilFlow ? _startTransfermovilPayment : _startPayment,
          ),
        ],
      ),
    );
  }

  Widget _buildTimedOutCard(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          const Icon(Icons.hourglass_bottom,
              size: 48, color: AppColors.warning),
          const SizedBox(height: AppSpacing.md),
          Text(
            '¿Ya completaste el pago?',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Tardamos en recibir la confirmación. Verifica ahora.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Verificar estado',
            icon: Icons.refresh,
            onPressed: _verifyNow,
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingCard(ThemeData theme, PaymentProvider paymentProvider) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Esperando confirmación del pago...',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Completaste el pago en ${paymentProvider.isInternational ? 'la pasarela Bidaiondo' : 'el navegador'}; '
            'confirmamos automáticamente cada 3 segundos (máximo 60 s).',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Ya pagué, verificar ahora',
            icon: Icons.refresh,
            expanded: false,
            height: 44,
            onPressed: _verifyNow,
          ),
        ],
      ),
    );
  }

  Widget _buildTransfermovilCard(ThemeData theme) {
    final pending = context.watch<PaymentProvider>().transfermovilPending;
    if (pending == null) return const SizedBox.shrink();
    final amountLabel =
        pending.amountCup.truncateToDouble() == pending.amountCup
            ? pending.amountCup.toStringAsFixed(0)
            : pending.amountCup.toStringAsFixed(2);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          const Icon(Icons.qr_code_2, size: 48, color: AppColors.link),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Completa el pago en Transfermóvil',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Escanea el código QR en Transfermóvil (servicio Pago en Línea) o '
            'abre la app con los datos cargados para pagar $amountLabel CUP a '
            'PEDROCARR (proveedor 4113072). Conserva tu referencia como '
            'comprobante.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Ver código QR de pago',
            icon: Icons.qr_code_2,
            onPressed: _showTransfermovilQrSheet,
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceInput,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Referencia de pago (id_transaccion)',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.onSurfaceSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        pending.reference,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  tooltip: 'Copiar referencia',
                  icon: const Icon(Icons.copy, size: 20, color: AppColors.link),
                  onPressed: () => _copyReference(pending.reference),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline,
                  size: 16, color: AppColors.onSurfaceTertiary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'La reserva se confirma cuando PEDROCARR verifique el pago '
                  'en su cuenta. Puedes seguir el estado en "Mis reservas".',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.onSurfaceTertiary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Ya pagué, ver mis viajes',
            icon: Icons.event_available,
            onPressed: _viewReservations,
          ),
          TextButton(
            onPressed: _cancelTransfermovil,
            child: const Text('Usar otra forma de pago'),
          ),
        ],
      ),
    );
  }
}

// ── Subwidgets ──────────────────────────────────────────────────────────

class _PaymentChannelCard extends StatelessWidget {
  const _PaymentChannelCard({
    required this.icon,
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
    this.recommended = false,
  });

  final IconData icon;
  final String label;
  final String description;
  final bool selected;
  final bool recommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surfaceInput,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outline,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.outline),
              ),
              child: Icon(icon, size: 20, color: AppColors.link),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurface,
                        ),
                      ),
                      if (recommended) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            border: Border.all(
                                color: AppColors.primary.withOpacity(0.5)),
                          ),
                          child: const Text(
                            'Recomendado',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.link,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.onSurfaceSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? AppColors.primary : Colors.transparent,
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.outline,
                  width: 2,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check,
                      size: 14, color: AppColors.onSurface)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _MethodChip extends StatelessWidget {
  const _MethodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surfaceInput,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_circle : Icons.credit_card,
              size: 16,
              color:
                  selected ? AppColors.onSurface : AppColors.onSurfaceSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected
                    ? AppColors.onSurface
                    : AppColors.onSurfaceTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TermsSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).padding.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.outline,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Text(
                'Términos y Condiciones',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface,
                ),
              ),
              const Spacer(),
              _CircleButton(
                icon: Icons.close,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Los pagos se realizan únicamente mediante tarjetas bancarias cubanas, '
            'billeteras Transfermóvil o EnZona, o efectivo en agencias autorizadas de PEDROCARR.',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.onSurfaceTertiary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'En caso de reembolso aprobado, la devolución se efectúa por el mismo método '
            'de pago utilizado (hasta 3 días hábiles en pasarela de tarjetas).',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.onSurfaceTertiary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Entendido',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

class _PaymentInfoSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        top: AppSpacing.lg,
        bottom: MediaQuery.of(context).padding.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.outline,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Icon(Icons.info_outline, size: 20, color: AppColors.link),
              const SizedBox(width: 8),
              const Text(
                'Información sobre el pago',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurface,
                ),
              ),
              const Spacer(),
              _CircleButton(
                icon: Icons.close,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoCard(
            title: 'Transfermóvil (Pago en Línea)',
            description:
                'Escanea el código QR o abre la app directamente desde tu teléfono. '
                'La confirmación llega en segundos.',
          ),
          const SizedBox(height: AppSpacing.sm),
          _InfoCard(
            title: 'EnZona (Pago nacional)',
            description:
                'Paga en CUP desde tu billetera electrónica EnZona de forma segura e inmediata.',
          ),
          const SizedBox(height: AppSpacing.sm),
          _InfoCard(
            title: 'Reservas pendientes de pago',
            description:
                'Si eliges "Reservar sin pagar", la disponibilidad no queda garantizada '
                'hasta completar el pago en agencia u oficina.',
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Entendido',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceInput.withOpacity(0.7),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.onSurfaceTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PayLaterDialog extends StatelessWidget {
  const _PayLaterDialog({required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      title: Row(
        children: [
          const Icon(Icons.warning_amber_outlined,
              color: Color(0xFFFCD34D), size: 22),
          const SizedBox(width: 8),
          const Text(
            'Reservar sin pagar',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Las reservaciones pendientes de pago no tienen disponibilidad garantizada. '
            'Para asegurar su reservación es imprescindible completar el pago.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.onSurfaceSecondary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '¿Está seguro que desea dejar la reserva pendiente a pago?',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: AppColors.onSurfaceSecondary),
          ),
        ),
        ElevatedButton(
          onPressed: onConfirm,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.onSurface,
          ),
          child: const Text('Pagar más tarde'),
        ),
      ],
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceInput,
      shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 18, color: AppColors.onSurface),
        ),
      ),
    );
  }
}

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
