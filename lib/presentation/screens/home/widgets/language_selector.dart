import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/config/app_theme.dart';

/// Selector de idioma (ES / EN) con banderas SVG.
///
/// Se monta como botón pill con la bandera activa + código ISO. Al
/// pulsar, abre un [PopupMenuButton] con las dos opciones; la activa
/// lleva un icono de check. El menú se posiciona debajo del botón.
class LanguageSelector extends StatelessWidget {
  const LanguageSelector({
    super.key,
    required this.currentCode,
    required this.onChanged,
  });

  final String currentCode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final isSpanish = currentCode == 'es';
    return PopupMenuButton<String>(
      onSelected: onChanged,
      color: AppColors.surfaceContainer,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.outline),
      ),
      position: PopupMenuPosition.under,
      initialValue: currentCode,
      itemBuilder: (context) => [
        _menuItem('es', 'ES · Español', isSpanish),
        _menuItem('en', 'EN · English', !isSpanish),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.surfaceInput,
          border: Border.all(color: AppColors.outline),
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Row(
          children: [
            _LanguageFlag(code: currentCode),
            const SizedBox(width: AppSpacing.xs),
            Text(
              currentCode.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.onSurface,
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 16,
              color: AppColors.onSurfaceSecondary,
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String code, String label, bool selected) {
    return PopupMenuItem<String>(
      value: code,
      height: 48,
      child: Row(
        children: [
          _LanguageFlag(code: code),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.onSurface,
            ),
          ),
          const Spacer(),
          if (selected)
            const Icon(Icons.check, size: 16, color: AppColors.link),
        ],
      ),
    );
  }
}

/// Bandera del idioma como SVG inline.
class _LanguageFlag extends StatelessWidget {
  const _LanguageFlag({required this.code});

  final String code;

  static const String _spainSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <rect width="24" height="6" y="0" fill="#AA151B"/>
  <rect width="24" height="12" y="6" fill="#F1BF00"/>
  <rect width="24" height="6" y="18" fill="#AA151B"/>
</svg>''';

  static const String _ukSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <rect width="24" height="24" fill="#012169"/>
  <path d="M0 0L24 24M24 0L0 24" stroke="#FFFFFF" stroke-width="4"/>
  <path d="M0 0L24 24M24 0L0 24" stroke="#C8102E" stroke-width="2"/>
  <path d="M12 0V24M0 12H24" stroke="#FFFFFF" stroke-width="6"/>
  <path d="M12 0V24M0 12H24" stroke="#C8102E" stroke-width="3.5"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    final svg = code == 'es' ? _spainSvg : _ukSvg;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 20,
        height: 20,
        child: SvgPicture.string(svg, fit: BoxFit.fill),
      ),
    );
  }
}
