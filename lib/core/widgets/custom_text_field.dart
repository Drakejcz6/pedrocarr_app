import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';

/// Campo de texto con el estilo del sistema de diseño: fondo
/// surface-input, borde outline, etiqueta superior y toggle de
/// contraseña integrado.
class CustomTextField extends StatefulWidget {
  const CustomTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.prefixIcon,
    this.prefixText,
    this.suffix,
    this.obscure = false,
    this.validator,
    this.onChanged,
    this.onSaved,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.maxLength,
    this.errorText,
    this.autoFillHints,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final IconData? prefixIcon;
  final String? prefixText;
  final Widget? suffix;

  /// Si es true muestra el toggle de visibilidad (contraseñas).
  final bool obscure;

  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String?>? onSaved;
  final TextInputType? keyboardType;
  final List<dynamic>? inputFormatters;
  final TextInputAction? textInputAction;
  final bool enabled;
  final bool readOnly;
  final VoidCallback? onTap;
  final int maxLines;
  final int? maxLength;

  /// Error externo (p. ej. devuelto por la API por campo).
  final String? errorText;

  final Iterable<String>? autoFillHints;

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  bool _obscured = false;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscure;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          controller: widget.controller,
          obscureText: _obscured,
          validator: widget.validator,
          onChanged: widget.onChanged,
          onSaved: widget.onSaved,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          onTap: widget.onTap,
          maxLines: _obscured ? 1 : widget.maxLines,
          maxLength: widget.maxLength,
          autofillHints: widget.autoFillHints,
          inputFormatters: widget.inputFormatters is List<TextInputFormatter>
              ? widget.inputFormatters as List<TextInputFormatter>
              : null,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.onSurface),
          decoration: InputDecoration(
            hintText: widget.hint,
            prefixIcon: widget.prefixIcon != null
                ? Icon(widget.prefixIcon, size: 22, color: AppColors.onSurfaceSecondary)
                : null,
            prefixText: widget.prefixText,
            prefixStyle:
                Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.onSurface),
            errorText: widget.errorText,
            suffixIcon: widget.obscure
                ? IconButton(
                    icon: Icon(
                      _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      size: 22,
                      color: AppColors.onSurfaceSecondary,
                    ),
                    onPressed: () => setState(() => _obscured = !_obscured),
                  )
                : widget.suffix,
          ),
        ),
      ],
    );
  }
}
