import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/config/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/services/transfermovil_service.dart';

/// Bottom sheet "Pago por Transfermóvil" (CUP).
///
/// Reproduce el modal oficial de PEDROCARR: muestra el **Código QR
/// Transfermóvil que genera el SERVIDOR** (`POST /payment` →
/// `data.data.qr`, PNG en base64, con su propio `id_transaccion`), la
/// referencia como comprobante y, en Android, un botón que abre
/// Transfermóvil con el deeplink oficial construido desde `qrJson`
/// (`transfermovil://tm_compra_en_linea/action?...`).
///
/// Si el backend no devolviera imagen, se genera localmente el mismo
/// payload del comercio como fallback.
///
/// Flujo del usuario con esta opción:
/// 1. Abre Transfermóvil → botón flotante "Pago en Línea" → escanear QR.
/// 2. Confirma la operación (importe y proveedor salen pre-cargados).
/// 3. PEDROCARR recibe el pago asociado al id_transaccion que generó y
///    confirma la reserva (la app lo sondea con check-standby).
class TransfermovilQrSheet extends StatefulWidget {
  const TransfermovilQrSheet({
    super.key,
    required this.pending,
    required this.onViewReservations,
    this.serverQrBase64 = '',
    this.title = 'Pago por Transfermóvil',
  });

  /// Pago preparado (referencia + importe).
  final PendingPaymentResult pending;

  /// QR PNG en base64 devuelto por el servidor (si existe se muestra
  /// tal cual, igual que en la web oficial).
  final String serverQrBase64;

  /// Título de la hoja (Transfermóvil/EnZona).
  final String title;

  /// Acción de "Ya pagué, ver mis viajes".
  final VoidCallback onViewReservations;

  @override
  State<TransfermovilQrSheet> createState() => _TransfermovilQrSheetState();
}

class _TransfermovilQrSheetState extends State<TransfermovilQrSheet> {
  bool _openingApp = false;

  String get _amountLabel {
    final amount = widget.pending.amountCup;
    return amount.truncateToDouble() == amount
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
  }

  String get _qrData => TransfermovilService.buildQrPayloadText(
        amountInCup: widget.pending.amountCup,
        idTransaccion: widget.pending.reference,
      );

  /// Bytes del QR del servidor (base64) o null si no llegó imagen.
  Uint8List? get _serverQrBytes {
    final raw = widget.serverQrBase64;
    if (raw.isEmpty) return null;
    try {
      return Uint8List.fromList(base64Decode(raw));
    } on FormatException {
      return null;
    }
  }

  Future<void> _copy(String value, String toast) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) showAppToast(context, toast);
  }

  Future<void> _openTransfermovil() async {
    setState(() => _openingApp = true);
    try {
      await TransfermovilService.openTransfermovilApp(
        amountInCup: widget.pending.amountCup,
        idTransaccion: widget.pending.reference,
      );
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          'No se pudo abrir Transfermóvil. Escanea el QR o verifica que la '
          'app esté instalada.',
        );
      }
    } finally {
      if (mounted) setState(() => _openingApp = false);
    }
  }

  /// Muestra el diálogo de confirmación al intentar cerrar el QR
  /// (advertencia de 60 minutos de bloqueo).
  Future<void> _confirmClose() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        title: const Text(
          '¿Está seguro de cerrar?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.onSurface,
          ),
        ),
        content: const Text(
          'Si cierra este diálogo antes de efectuar el pago, tendrá que '
          'esperar 60 minutos antes de volver a intentarlo.',
          style: TextStyle(
            fontSize: 14,
            color: AppColors.onSurfaceTertiary,
            height: 1.45,
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surfaceInput,
                      foregroundColor: AppColors.onSurface,
                      side: const BorderSide(color: AppColors.outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    child: const Text(
                      'Sí, cerrar',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onSurface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    child: const Text(
                      'Seguir pagando',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        border: Border(
          top: BorderSide(color: AppColors.outline),
          left: BorderSide(color: AppColors.outline),
          right: BorderSide(color: AppColors.outline),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // ── Drag handle ────────────────────────────────────────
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

              // ── Header: título + botón cerrar ──────────────────────
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                  _CircleButton(
                    icon: Icons.close,
                    onTap: _confirmClose,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // ── Código QR Transfermóvil (220x220 blanco) ───────────
              Center(
                child: Container(
                  width: 220,
                  height: 220,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: _serverQrBytes != null
                      ? Image.memory(
                          _serverQrBytes!,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                        )
                      : QrImageView(
                          data: _qrData,
                          version: QrVersions.auto,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Color(0xFF141E33),
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Color(0xFF141E33),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ── Texto descriptivo ──────────────────────────────────
              const Text(
                'Use el código QR para escanearlo en la aplicación '
                'Transfermóvil, con el servicio de Pago en Línea',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurface,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // ── Estado "Esperando confirmación" ────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.link),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Text(
                    'Esperando confirmación del pago…',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.onSurfaceSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // ── Referencia de pago (id_transaccion) ────────────────
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Referencia de pago (id_transaccion)',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.onSurfaceSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          SelectableText(
                            widget.pending.reference,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: AppColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copiar referencia',
                      icon: const Icon(Icons.copy,
                          size: 20, color: AppColors.link),
                      onPressed: () => _copy(
                        widget.pending.reference,
                        'Referencia copiada',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // ── Importe ────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Importe a pagar',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      '$_amountLabel CUP',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.link,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ── Deep link a Transfermóvil (solo Android) ───────────
              if (TransfermovilService.isSupported) ...<Widget>[
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _openingApp ? null : _openTransfermovil,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.primary.withOpacity(0.2),
                      foregroundColor: AppColors.link,
                      side:
                          BorderSide(color: AppColors.primary.withOpacity(0.5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    icon: _openingApp
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(AppColors.link),
                            ),
                          )
                        : const Icon(Icons.smartphone, size: 18),
                    label: Text(
                      _openingApp
                          ? 'Abriendo Transfermóvil...'
                          : 'Pagar por Transfermóvil',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'Si se encuentra en su celular, puede usar este botón para '
                  'abrir directamente la aplicación de Transfermóvil con los '
                  'datos necesarios para pagar',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.onSurfaceSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // ── Botón primario: Ya pagué, ver mis viajes ───────────
              PrimaryButton(
                label: 'Ya pagué, ver mis viajes',
                icon: Icons.event_available,
                height: 48,
                onPressed: widget.onViewReservations,
              ),
              const SizedBox(height: AppSpacing.sm),

              // ── Link: Cerrar ────────────────────────────────────────
              Center(
                child: TextButton(
                  onPressed: _confirmClose,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.onSurfaceSecondary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                  ),
                  child: const Text(
                    'Cerrar',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón circular reutilizable (cerrar, info, etc.).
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
          child: Icon(icon, size: 18, color: AppColors.onSurfaceSecondary),
        ),
      ),
    );
  }
}
