import 'package:flutter/material.dart';

import 'core/config/app_navigator.dart';
import 'core/config/app_theme.dart';
import 'routes/app_routes.dart';

/// Widget raíz de PEDROCARR.
class PedrocarrApp extends StatelessWidget {
  const PedrocarrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PEDROCARR',
      debugShowCheckedModeBanner: false,
      navigatorKey: AppNavigator.key,
      theme: AppTheme.darkTheme,
      initialRoute: Routes.splash,
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}
