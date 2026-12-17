import 'package:flutter/material.dart';

import '../presentation/screens/auth/forgot_password_screen.dart';
import '../presentation/screens/auth/login_screen.dart';
import '../presentation/screens/auth/register_screen.dart';
import '../presentation/screens/contact/contact_screen.dart';
import '../presentation/screens/destinations/destinations_screen.dart';
import '../presentation/screens/home/home_shell.dart';
import '../presentation/screens/payment/payment_screen.dart';
import '../presentation/screens/payment/voucher_screen.dart';
import '../presentation/screens/profile/company_data_screen.dart';
import '../presentation/screens/reservation/reservation_wizard_screen.dart';
import '../presentation/screens/reservations/reservation_detail_screen.dart';
import '../presentation/screens/search/search_results_screen.dart';
import '../presentation/screens/splash/splash_screen.dart';
import '../presentation/screens/terms/terms_screen.dart';
import '../presentation/screens/tracking/tracking_screen.dart';
import '../data/models/reservation_model.dart';
import '../data/models/trip_model.dart';

/// Nombres de rutas de la aplicación.
class Routes {
  Routes._();

  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';
  static const String searchResults = '/search/results';
  static const String wizard = '/reservation/wizard';
  static const String payment = '/reservation/payment';
  static const String voucher = '/voucher';
  static const String reservationDetail = '/reservations/detail';
  static const String tracking = '/tracking';
  static const String destinations = '/destinations';
  static const String companyData = '/company-data';
  static const String contact = '/contact';
  static const String terms = '/terms';
}

class AppRoutes {
  AppRoutes._();

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case Routes.splash:
        return _material(const SplashScreen(), settings);
      case Routes.login:
        return _material(const LoginScreen(), settings);
      case Routes.register:
        return _material(const RegisterScreen(), settings);
      case Routes.forgotPassword:
        return _material(const ForgotPasswordScreen(), settings);
      case Routes.home:
        return _material(const HomeShell(), settings);
      case Routes.searchResults:
        return _material(const SearchResultsScreen(), settings);
      case Routes.wizard:
        return _material(
          ReservationWizardScreen(trip: settings.arguments as TripModel),
          settings,
        );
      case Routes.payment:
        return _material(
          PaymentScreen(reservation: settings.arguments as ReservationModel),
          settings,
        );
      case Routes.voucher:
        return _material(
          VoucherScreen(reservation: settings.arguments as ReservationModel),
          settings,
        );
      case Routes.reservationDetail:
        return _material(
          ReservationDetailScreen(reservationId: settings.arguments as String),
          settings,
        );
      case Routes.tracking:
        return _material(
          TrackingScreen(reservation: settings.arguments as ReservationModel),
          settings,
        );
      case Routes.destinations:
        return _material(
          DestinationsScreen(
            onGoToTab: settings.arguments as void Function(int)?,
          ),
          settings,
        );
      case Routes.companyData:
        return _material(const CompanyDataScreen(), settings);
      case Routes.contact:
        return _material(const ContactScreen(), settings);
      case Routes.terms:
        return _material(const TermsScreen(), settings);
      default:
        return _material(const SplashScreen(), settings);
    }
  }

  static MaterialPageRoute<dynamic> _material(
      Widget screen, RouteSettings settings) {
    return MaterialPageRoute<dynamic>(
        builder: (_) => screen, settings: settings);
  }
}
