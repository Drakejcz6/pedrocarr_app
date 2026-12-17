import 'package:flutter/material.dart';

/// Navigator global para que servicios sin BuildContext (interceptor 401,
/// notificaciones locales, etc.) puedan navegar.
class AppNavigator {
  AppNavigator._();

  static final GlobalKey<NavigatorState> key = GlobalKey<NavigatorState>();

  static BuildContext? get context => key.currentContext;

  static Future<dynamic> pushNamed(String route, {Object? arguments}) {
    final state = key.currentState;
    if (state == null) return Future.value();
    return state.pushNamed(route, arguments: arguments);
  }

  static void pushNamedAndRemoveUntil(String route, {Object? arguments}) {
    key.currentState?.pushNamedAndRemoveUntil(route, (_) => false, arguments: arguments);
  }
}
