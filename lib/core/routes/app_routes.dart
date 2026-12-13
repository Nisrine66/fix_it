import 'package:material_ui/material_ui.dart';

import '../../features/artisan/artisan_shell.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/signup_screen.dart';
import '../../features/client/client_home_page.dart';

/// Déclaration centralisée des routes nommées et de la navigation de l'application.
class AppRoutes {
  const AppRoutes._();

  static const String login = '/login';
  static const String signup = '/signup';
  static const String clientHome = '/client';
  static const String artisanHome = '/artisan';

  /// Retourne la route d'accueil correspondant au rôle de l'utilisateur.
  static String homeRouteForRole(String role) {
    return role.toLowerCase().trim() == 'artisan' ? artisanHome : clientHome;
  }

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      signup => const SignUpScreen(),
      clientHome => const ClientHomePage(),
      artisanHome => const ArtisanShell(),
      login || _ => const LoginScreen(),
    };

    return PageRouteBuilder<void>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.04, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
