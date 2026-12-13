import 'package:material_ui/material_ui.dart';

import 'core/constants/app_constants.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/artisan/artisan_shell.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/client/client_home_page.dart';
import 'models/utilisateur.dart';
import 'services/auth_service.dart';
import 'services/supabase_service.dart';

/// Configuration racine de l'application Fix It (MaterialApp, thème, routes).
class FixItApp extends StatelessWidget {
  const FixItApp({super.key});

  @override
  Widget build(BuildContext context) {
    final hasSession = SupabaseService.isInitialized &&
        SupabaseService.client.auth.currentSession != null;

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: hasSession ? const _SessionGate() : const LoginScreen(),
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}

/// Vérifie le rôle de la session active et affiche l'espace correspondant.
class _SessionGate extends StatefulWidget {
  const _SessionGate();

  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  late final Future<Utilisateur?> _profileFuture =
      AuthService().getCurrentUtilisateur();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Utilisateur?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: AppTheme.backgroundWhite,
            body: Center(
              child: CircularProgressIndicator(color: AppTheme.primaryOrange),
            ),
          );
        }

        final user = snapshot.data;
        if (snapshot.hasError || user == null) {
          return const LoginScreen();
        }

        return AppRoutes.homeRouteForRole(user.role) == AppRoutes.artisanHome
            ? const ArtisanShell()
            : const ClientHomePage();
      },
    );
  }
}
