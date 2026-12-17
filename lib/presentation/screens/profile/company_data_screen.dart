import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/pedrocarr_wordmark.dart';

/// Pantalla "Datos de la empresa" según el diseño Stitch.
///
/// - Cabecera fija con botón atrás y wordmark centrado.
/// - Tarjeta de marca con métricas (ómnibus, destinos, fundación).
/// - Datos de contacto en lista agrupada con copiar al portapapeles.
/// - Redes sociales oficiales (Facebook, Instagram, TikTok, YouTube).
/// - Mapa vectorial estilizado con zoom y "Cómo llegar".
class CompanyDataScreen extends StatefulWidget {
  const CompanyDataScreen({super.key});

  @override
  State<CompanyDataScreen> createState() => _CompanyDataScreenState();
}

class _CompanyDataScreenState extends State<CompanyDataScreen> {
  double _mapZoom = 1.0;

  void _copyToClipboard(String value) {
    Clipboard.setData(ClipboardData(text: value));
    showAppToast(
      context,
      'Copiado: $value',
      bottomOffset: AppSpacing.lg,
    );
  }

  Future<void> _openUrl(String url, {String? toast}) async {
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (!opened) {
        showAppToast(context, 'No se pudo abrir el enlace.',
            bottomOffset: AppSpacing.lg);
      } else if (toast != null) {
        showAppToast(context, toast, bottomOffset: AppSpacing.lg);
      }
    } catch (e) {
      if (!mounted) return;
      showAppToast(context, friendlyError(e), bottomOffset: AppSpacing.lg);
    }
  }

  void _openDirections() {
    final url = 'https://www.google.com/maps/dir/?api=1&destination='
        '${Uri.encodeComponent(AppConstants.companyAddress)}';
    _openUrl(url,
        toast: 'Abriendo ruta hacia ${AppConstants.companyAddressShort}');
  }

  void _setZoom(double zoom) {
    setState(() => _mapZoom = zoom.clamp(1.0, 1.4).toDouble());
  }

  // ── Construcción ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildBrandHero(theme),
                  const SizedBox(height: AppSpacing.lg),
                  _buildContactDetails(theme),
                  const SizedBox(height: AppSpacing.lg),
                  _buildSocialSection(theme),
                  const SizedBox(height: AppSpacing.lg),
                  _buildMapSection(theme),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceHeader.withOpacity(0.95),
        border: Border(
          bottom: BorderSide(color: AppColors.outline.withOpacity(0.6)),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: AppSpacing.lg),
          Material(
            color: AppColors.surfaceInput,
            shape:
                const CircleBorder(side: BorderSide(color: AppColors.outline)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.of(context).maybePop(),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.arrow_back,
                  size: 20,
                  color: AppColors.onSurface,
                ),
              ),
            ),
          ),
          const Expanded(
            child: Center(child: PedrocarrWordmark(height: 32)),
          ),
          const SizedBox(width: AppSpacing.lg, height: 40),
        ],
      ),
    );
  }

  // ── Marca y métricas ────────────────────────────────────────────────

  Widget _buildBrandHero(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardSm),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.outline.withOpacity(0.8)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'EMPRESA VERIFICADA',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 0.6,
                  color: AppColors.link,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(Icons.verified, size: 14, color: AppColors.link),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppConstants.companyName,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 28,
              height: 34 / 28,
              letterSpacing: -0.3,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppConstants.companyDescription,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          IntrinsicHeight(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceInput.withOpacity(0.7),
                border: Border.all(color: AppColors.outline.withOpacity(0.6)),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildMetric(theme, '34+', 'Ómnibus'),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppColors.outline.withOpacity(0.6),
                  ),
                  _buildMetric(theme, '15', 'Destinos'),
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppColors.outline.withOpacity(0.6),
                  ),
                  _buildMetric(theme, '2022', 'Fundada'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetric(ThemeData theme, String value, String label) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 0.6,
                color: AppColors.onSurfaceSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Datos de contacto ──────────────────────────────────────────────

  Widget _buildContactDetails(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Datos de contacto',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: AppColors.outline.withOpacity(0.8)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              _ContactRow(
                icon: Icons.location_on,
                label: 'DIRECCIÓN',
                value: AppConstants.companyAddress,
                trailing: Icons.content_copy,
                onTap: () => _copyToClipboard(AppConstants.companyAddress),
              ),
              Divider(
                height: 1,
                color: AppColors.outline.withOpacity(0.6),
              ),
              _ContactRow(
                icon: Icons.schedule,
                label: 'HORARIO DE ATENCIÓN',
                value: AppConstants.companySchedule,
                onTap: null,
              ),
              Divider(
                height: 1,
                color: AppColors.outline.withOpacity(0.6),
              ),
              _ContactRow(
                icon: Icons.call,
                label: 'TELÉFONO',
                value: AppConstants.companyPhone,
                trailing: Icons.content_copy,
                onTap: () => _copyToClipboard(AppConstants.companyPhone),
              ),
              Divider(
                height: 1,
                color: AppColors.outline.withOpacity(0.6),
              ),
              _ContactRow(
                icon: Icons.mail,
                label: 'CORREO',
                value: AppConstants.companyEmail,
                trailing: Icons.content_copy,
                onTap: () => _copyToClipboard(AppConstants.companyEmail),
              ),
              Divider(
                height: 1,
                color: AppColors.outline.withOpacity(0.6),
              ),
              _ContactRow(
                icon: Icons.language,
                label: 'SITIO WEB',
                value: AppConstants.companyWebsiteLabel,
                valueColor: AppColors.link,
                trailing: Icons.open_in_new,
                onTap: () => _openUrl(
                  AppConstants.companyWebsiteUrl,
                  toast: 'Abriendo www.pedrocarr.com',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Redes sociales ──────────────────────────────────────────────────

  Widget _buildSocialSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Redes sociales',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              'Canales oficiales',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: AppSpacing.md,
          crossAxisSpacing: AppSpacing.md,
          childAspectRatio: 165 / 64,
          children: [
            _SocialCard(
              svg: SocialIcons.facebook,
              name: 'Facebook',
              handle: '@pedrocarrcuba',
              onTap: () => _openUrl(
                AppConstants.companyFacebookUrl,
                toast: 'Abriendo Facebook · @pedrocarrcuba',
              ),
            ),
            _SocialCard(
              svg: SocialIcons.instagram,
              name: 'Instagram',
              handle: '@pedrocarr.cuba',
              onTap: () => _openUrl(
                AppConstants.companyInstagramUrl,
                toast: 'Abriendo Instagram · @pedrocarr.cuba',
              ),
            ),
            _SocialCard(
              svg: SocialIcons.tiktok,
              name: 'TikTok',
              handle: '@pedrocarr',
              onTap: () => _openUrl(
                AppConstants.companyTiktokUrl,
                toast: 'Abriendo TikTok · @pedrocarr',
              ),
            ),
            _SocialCard(
              svg: SocialIcons.youtube,
              name: 'YouTube',
              handle: 'PedroCarr Cuba',
              onTap: () => _openUrl(
                AppConstants.companyYoutubeUrl,
                toast: 'Abriendo YouTube · PedroCarr Cuba',
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Mapa ────────────────────────────────────────────────────────────

  Widget _buildMapSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Ubicación en el mapa',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              'Miramar, La Habana',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: AppColors.outline.withOpacity(0.8)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Stack(
                children: [
                  SizedBox(
                    height: 224,
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(AppRadius.xl),
                      ),
                      child: Transform.scale(
                        scale: _mapZoom,
                        alignment: Alignment.center,
                        child: const CustomPaint(
                          size: Size.zero,
                          painter: _CompanyMapPainter(),
                        ),
                      ),
                    ),
                  ),
                  // Distrito flotante.
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.sm,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHeader.withOpacity(0.85),
                        border: Border.all(
                          color: AppColors.onSurface.withOpacity(0.15),
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 8, color: AppColors.primary),
                          SizedBox(width: AppSpacing.xs),
                          Text(
                            AppConstants.companyDistrict,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Controles de zoom.
                  Positioned(
                    top: AppSpacing.sm,
                    right: AppSpacing.sm,
                    child: Column(
                      children: [
                        _MapControl(
                          icon: Icons.add,
                          onTap: () => _setZoom(_mapZoom + 0.15),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _MapControl(
                          icon: Icons.remove,
                          onTap: () => _setZoom(_mapZoom - 0.15),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _MapControl(
                          icon: Icons.my_location,
                          highlight: true,
                          onTap: () {
                            setState(() => _mapZoom = 1.0);
                            showAppToast(
                              context,
                              'Mapa centrado en Oficina Central PedroCarr',
                              bottomOffset: AppSpacing.lg,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: AppColors.outline.withOpacity(0.6)),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Oficina Central PedroCarr',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppConstants.companyAddressShort,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: AppColors.onSurfaceSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: _openDirections,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.directions,
                                  size: 18,
                                  color: AppColors.onSurface,
                                ),
                                SizedBox(width: AppSpacing.xs),
                                Text(
                                  'Cómo llegar',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Subwidgets privados ────────────────────────────────────────────────

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.valueColor,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final IconData? trailing;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.card,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surfaceInput,
                  border: Border.all(color: AppColors.outline.withOpacity(0.8)),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, size: 18, color: AppColors.link),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.6,
                        color: AppColors.onSurfaceSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: valueColor ?? AppColors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null)
                Icon(
                  trailing,
                  size: 18,
                  color: AppColors.onSurfaceSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SocialCard extends StatelessWidget {
  const _SocialCard({
    required this.svg,
    required this.name,
    required this.handle,
    required this.onTap,
  });

  final String svg;
  final String name;
  final String handle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: const BorderSide(color: AppColors.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.15),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                ),
                child: Center(
                  child: SvgPicture.string(svg, width: 20, height: 20),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      handle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.onSurfaceSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapControl extends StatelessWidget {
  const _MapControl({
    required this.icon,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceContainer.withOpacity(0.9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            icon,
            size: 18,
            color: highlight ? AppColors.link : AppColors.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Iconos de redes sociales (SVG del diseño Stitch, color link).
class SocialIcons {
  SocialIcons._();

  static const String facebook = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path d="M13.5 22v-8h2.7l.4-3h-3.1V9.1c0-.9.3-1.5 1.6-1.5h1.6V5c-.3 0-1.3-.1-2.4-.1-2.4 0-4 1.4-4 4.1V11H7.5v3h2.8v8h3.2z" fill="#60A5FA"/>
</svg>''';

  static const String instagram = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#60A5FA" stroke-width="2">
  <rect x="3" y="3" width="18" height="18" rx="5"/>
  <circle cx="12" cy="12" r="4"/>
  <circle cx="17.5" cy="6.5" r="1" fill="#60A5FA" stroke="none"/>
</svg>''';

  static const String tiktok = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path d="M16.6 5.8A4.8 4.8 0 0 0 20 7.2v3a7.7 7.7 0 0 1-3.4-.9v5.9a5.6 5.6 0 1 1-4.8-5.5v3.1a2.6 2.6 0 1 0 1.8 2.4V3h3v2.8z" fill="#60A5FA"/>
</svg>''';

  static const String youtube = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path d="M21.6 7.2a2.7 2.7 0 0 0-1.9-1.9C18 4.8 12 4.8 12 4.8s-6 0-7.7.5A2.7 2.7 0 0 0 2.4 7.2 28.4 28.4 0 0 0 2 12a28.4 28.4 0 0 0 .4 4.8 2.7 2.7 0 0 0 1.9 1.9c1.7.5 7.7.5 7.7.5s6 0 7.7-.5a2.7 2.7 0 0 0 1.9-1.9A28.4 28.4 0 0 0 22 12a28.4 28.4 0 0 0-.4-4.8zM10 15V9l5.2 3L10 15z" fill="#60A5FA"/>
</svg>''';
}

/// Mapa vectorial estilizado de Miramar (réplica del SVG del diseño).
class _CompanyMapPainter extends CustomPainter {
  const _CompanyMapPainter();

  static const Color _sea = Color(0xFF0F1C36);
  static const Color _coast = Color(0xFF1E3A6E);
  static const Color _block = Color(0xFF18243E);
  static const Color _blockActive = Color(0xFF1D2B4A);
  static const Color _avenue1 = Color(0xFF2B3B5E);
  static const Color _avenue2 = Color(0xFF334770);
  static const Color _avenue3 = Color(0xFF3B5385);
  static const Color _label = Color(0xFF94A3B8);
  static const Color _link = Color(0xFF60A5FA);
  static const Color _pin = Color(0xFF2563EB);

  void _labelText(
    Canvas canvas,
    double scale,
    String text,
    double x,
    double y, {
    Color color = _label,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(x * scale, y * scale));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 360.0;
    final w = size.width;
    final h = size.height;

    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));

    // Fondo del suelo.
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _block);

    canvas.save();
    canvas.scale(scale, scale);

    // Mar y línea de costa.
    final sea = Path()
      ..moveTo(0, 0)
      ..lineTo(360, 0)
      ..lineTo(360, 42)
      ..cubicTo(295, 48, 220, 34, 150, 40)
      ..cubicTo(90, 45, 45, 36, 0, 42)
      ..close();
    canvas.drawPath(sea, Paint()..color = _sea);
    final coast = Path()
      ..moveTo(0, 42)
      ..cubicTo(45, 36, 90, 45, 150, 40)
      ..cubicTo(220, 34, 295, 48, 360, 42);
    canvas.drawPath(
      coast,
      Paint()
        ..color = _coast
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Manzanas de la ciudad.
    void block(double x, double y, double w, double h, {Color? color}) {
      final rect = Rect.fromLTWH(x, y, w, h);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(4));
      canvas.drawRRect(rrect, Paint()..color = color ?? _block);
    }

    block(24, 64, 76, 44);
    block(116, 64, 84, 44);
    block(216, 64, 120, 44);
    block(24, 124, 76, 46);
    // Manzana destacada (oficina).
    final active = RRect.fromRectAndRadius(
      const Rect.fromLTWH(116, 124, 84, 46),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      active,
      Paint()
        ..color = _blockActive
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      active,
      Paint()
        ..color = _pin.withOpacity(0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    block(216, 124, 120, 46);
    block(24, 186, 76, 30);
    block(116, 186, 84, 30);
    block(216, 186, 120, 30);

    // Avenidas horizontales.
    void line(
        double x1, double y1, double x2, double y2, Color color, double width) {
      canvas.drawLine(
        Offset(x1, y1),
        Offset(x2, y2),
        Paint()
          ..color = color
          ..strokeWidth = width,
      );
    }

    line(0, 56, 360, 56, _avenue1, 6);
    line(0, 116, 360, 116, _avenue2, 7);
    line(0, 178, 360, 178, _avenue3, 8);

    // Calles verticales.
    line(108, 42, 108, 224, _avenue2, 7);
    line(208, 42, 208, 224, _avenue1, 6);

    // Halos del pin.
    canvas.drawCircle(
      const Offset(156, 142),
      24,
      Paint()..color = _pin.withOpacity(0.20),
    );
    canvas.drawCircle(
      const Offset(156, 142),
      12,
      Paint()..color = _pin.withOpacity(0.35),
    );

    // Pin.
    final pin = Path()
      ..moveTo(156, 116)
      ..cubicTo(146.6, 116, 139, 123.6, 139, 133)
      ..cubicTo(139, 145.6, 156, 161, 156, 161)
      ..cubicTo(156, 161, 173, 145.6, 173, 133)
      ..cubicTo(173, 123.6, 165.4, 116, 156, 116)
      ..close();
    canvas.drawPath(
      pin,
      Paint()
        ..color = _pin
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      pin,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      const Offset(156, 133),
      5,
      Paint()..color = Colors.white,
    );

    canvas.restore();

    // Etiquetas (sin escala para que no se deformen).
    _labelText(canvas, scale, '1ra Avenida', 16, 48);
    _labelText(canvas, scale, '3ra Avenida', 16, 108);
    _labelText(canvas, scale, '5ta Avenida', 16, 170);
    _labelText(canvas, scale, 'Calle 0', 114, 86);
    _labelText(canvas, scale, 'Litoral · Playa', 275, 22, color: _link);
  }

  @override
  bool shouldRepaint(covariant _CompanyMapPainter oldDelegate) => false;
}
