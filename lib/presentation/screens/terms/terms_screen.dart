import 'package:flutter/material.dart';

import '../../../core/config/app_theme.dart';

/// Términos y condiciones del servicio PEDROCARR.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  Widget _section(BuildContext context, String title, String body) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Text(
          body,
          textAlign: TextAlign.start,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: AppColors.onSurfaceTertiary),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Términos y condiciones')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          _section(
            context,
            'Acerca del servicio',
            'PEDROCARR es una plataforma cubana de reserva y compra de pasajes '
            'de ómnibus interprovinciales. La aplicación permite buscar los '
            'viajes disponibles entre provincias, elegir la fecha, los '
            'asientos y los pasajeros, crear una reserva y pagarla con '
            'seguridad mediante come2pay. Al utilizar el servicio aceptas '
            'cumplir estos términos en su totalidad; si no estás de acuerdo '
            'con alguno de ellos, no debes usar la aplicación.',
          ),
          _section(
            context,
            'Reservas y pagos',
            'Una reserva queda confirmada únicamente después de completar el '
            'pago con come2pay. Hasta ese momento, los asientos '
            'seleccionados permanecen bloqueados de forma temporal y pueden '
            'ser liberados si la transacción no se completa. Los precios se '
            'muestran en CUP, EUR o USD según la moneda seleccionada en tu '
            'perfil y pueden variar sin previo aviso. Conserva el código de '
            'tu reserva: lo necesitarás para abordar el ómnibus.',
          ),
          _section(
            context,
            'Datos personales',
            'Para emitir el pasaje recopilamos el nombre, el número de carnet '
            'de identidad y el teléfono de cada pasajero. Estos datos se '
            'envían al operador del transporte exclusivamente para gestionar '
            'tu reserva. El escaneo del QR del carné se procesa en tu propio '
            'dispositivo y solo sirve para autocompletar el formulario; ni '
            'la imagen ni el contenido del código se guardan en nuestros '
            'servidores.',
          ),
          _section(
            context,
            'Ubicación y permisos',
            'La ubicación GPS se utiliza, con tu permiso, para mostrar el '
            'seguimiento del ómnibus en la ruta y calcular el camino hasta la '
            'terminal de salida. La cámara solo se emplea para escanear el QR '
            'del carné y agilizar el registro de los pasajeros. Puedes '
            'revocar estos permisos en cualquier momento desde los ajustes '
            'del sistema, aunque algunas funciones dejarán de estar '
            'disponibles.',
          ),
          _section(
            context,
            'Notificaciones',
            'PEDROCARR envía notificaciones locales desde tu propio '
            'dispositivo: la confirmación del pasaje una vez completado el '
            'pago y un recordatorio un día antes de la salida de tu viaje. '
            'Estos avisos no requieren conexión a internet y puedes '
            'activarlos o desactivarlos desde tu perfil o desde los ajustes '
            'del sistema.',
          ),
          _section(
            context,
            'Modo offline',
            'Los datos que consultas (destinos, resultados de búsqueda y '
            'reservas) se guardan en tu dispositivo para que puedas verlos '
            'sin conexión. Al recuperar la red, la aplicación sincroniza '
            'automáticamente la información con el servidor y descarga los '
            'cambios pendientes. Algunas acciones, como pagar una reserva o '
            'crear una nueva, sí requieren conexión a internet.',
          ),
          const Divider(color: AppColors.outline),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Última actualización: diciembre de 2026',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.onSurfaceSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
