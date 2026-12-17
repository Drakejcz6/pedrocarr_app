import 'dart:async';

import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// Toast flotante estilo Stitch: píldora `rounded-full` con fondo
/// surface-container, borde primary/60, sombra suave e icono de
/// verificación en color link.
///
/// Se muestra sobre el overlay raíz, centrado horizontalmente, y se
/// oculta automáticamente a los 2.2 segundos (250ms de fundido).
void showAppToast(
  BuildContext context,
  String message, {
  double bottomOffset = 84,
  Duration duration = const Duration(milliseconds: 2200),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  OverlayEntry? entry;
  entry = OverlayEntry(
    builder: (_) => _ToastView(
      message: message,
      bottomOffset: bottomOffset,
      duration: duration,
      onRemove: () {
        if (entry != null && entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    required this.message,
    required this.bottomOffset,
    required this.duration,
    required this.onRemove,
  });

  final String message;
  final double bottomOffset;
  final Duration duration;
  final VoidCallback onRemove;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final Animation<double> _offset = Tween<double>(
    begin: 12,
    end: 0,
  ).animate(CurvedAnimation(parent: _fade, curve: Curves.easeOut));

  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _fade.forward();
    _hideTimer = Timer(widget.duration, () async {
      await _fade.reverse();
      widget.onRemove();
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = (media.size.width - 32).clamp(0.0, 358.0).toDouble();

    return Positioned(
      bottom: widget.bottomOffset + media.viewInsets.bottom,
      left: (media.size.width - width) / 2,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: _fade,
          child: AnimatedBuilder(
            animation: _offset,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(0, _offset.value),
                child: child,
              );
            },
            child: Container(
              width: width,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(color: AppColors.primary.withOpacity(0.6)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x73000000),
                    blurRadius: 24,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle,
                    size: 18,
                    color: AppColors.link,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      widget.message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
