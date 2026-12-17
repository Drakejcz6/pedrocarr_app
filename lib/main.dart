import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'app.dart';
import 'core/notifications/local_notifications_service.dart';
import 'core/offline/connectivity_service.dart';
import 'core/offline/offline_cache.dart';
import 'core/storage/token_storage.dart';
import 'presentation/providers/app_data_provider.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/payment_provider.dart';
import 'presentation/providers/reservation_provider.dart';
import 'presentation/providers/search_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Orientación vertical y barras del sistema.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Almacenamiento persistente: sesión activa en el móvil.
  final prefs = await SharedPreferences.getInstance();
  await TokenStorage.instance.init(prefs);
  await OfflineCache.instance.init(prefs);

  // Símbolos de fecha para formatear en español e inglés.
  await initializeDateFormatting('es', null);
  await initializeDateFormatting('en', null);

  // Zonas horarias para las notificaciones programadas (1 día antes).
  tzdata.initializeTimeZones();

  // Notificaciones locales.
  await LocalNotificationsService.instance.init();

  // Monitor de conexión (activa la sincronización al volver la red).
  await ConnectivityService.instance.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppDataProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => SearchProvider()),
        ChangeNotifierProvider(create: (_) => ReservationProvider()),
        ChangeNotifierProvider(create: (_) => PaymentProvider()),
      ],
      child: const PedrocarrApp(),
    ),
  );
}
