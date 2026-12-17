import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import 'contact_modal.dart';

/// Pantalla de contacto con soporte (ruta `/contact`).
///
/// Reutiliza el mismo formulario del modal "Contáctanos" del diseño
/// Stitch y añade los canales directos de correo y teléfono.
class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  Future<void> _openExternal(BuildContext context, String url) async {
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!context.mounted) return;
      if (!opened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir la aplicación.')),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Contacto')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.outline),
              ),
              child: const ContactForm(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Contacto directo', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.alternate_email,
                      color: AppColors.link,
                    ),
                    title: const Text('Correo'),
                    subtitle: const Text(AppConstants.supportEmail),
                    onTap: () =>
                        _openExternal(context, 'mailto:${AppConstants.supportEmail}'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.phone_outlined,
                      color: AppColors.link,
                    ),
                    title: const Text('Teléfono'),
                    subtitle: const Text(AppConstants.supportPhone),
                    onTap: () =>
                        _openExternal(context, 'tel:${AppConstants.supportPhone}'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
