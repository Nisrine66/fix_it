/*import 'package:flutter/material.dart';

import 'app.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initialize();
  runApp(const FixItApp());
}*/

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants/app_constants.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/artisan/artisan_shell.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/client/devis/devis_page.dart';
import 'features/client/evaluations/evaluation_page.dart';
import 'features/client/messages/messages_page.dart';
import 'features/client/profile/profile_page.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initialize();
  runApp(const _FixItTestApp());
}

class _FixItTestApp extends StatefulWidget {
  const _FixItTestApp();

  @override
  State<_FixItTestApp> createState() => _FixItTestAppState();
}

class _FixItTestAppState extends State<_FixItTestApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final StreamSubscription<AuthState> _authSub;
  Session? _session = SupabaseService.client.auth.currentSession;

  @override
  void initState() {
    super.initState();
    _authSub = SupabaseService.client.auth.onAuthStateChange.listen((data) {
      if (!mounted) return;
      setState(() => _session = data.session);
      if (data.event == AuthChangeEvent.signedIn) {
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
    });
  }

  @override
  void dispose() {
    _authSub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      home: _session == null
          ? const LoginScreen()
          : _RoleDispatcher(userId: _session!.user.id),
    );
  }
}

/// Charge le rôle (`artisan` ou `client`) depuis `public.utilisateurs`
/// et affiche l'espace correspondant.
class _RoleDispatcher extends StatelessWidget {
  const _RoleDispatcher({required this.userId});

  final String userId;

  Future<String> _fetchRole() async {
    final row = await SupabaseService.client
        .from('utilisateurs')
        .select('role')
        .eq('id', userId)
        .maybeSingle();
    return (row?['role'] ?? 'client').toString().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _fetchRole(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: AppTheme.primaryOrange),
            ),
          );
        }
        if (snap.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Erreur chargement profil : ${snap.error}'),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => SupabaseService.client.auth.signOut(),
                      child: const Text('Se déconnecter'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final role = snap.data;
        if (role == 'artisan') {
          return const ArtisanShell();
        }
        return const _ClientTestShell();
      },
    );
  }
}

class _ClientTestShell extends StatefulWidget {
  const _ClientTestShell();

  @override
  State<_ClientTestShell> createState() => _ClientTestShellState();
}

class _ClientTestShellState extends State<_ClientTestShell> {
  int _index = 0;

  final List<Widget> _pages = const [
    DevisPage(),
    MessagesPage(),
    EvaluationPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _index,
        selectedItemColor: AppTheme.primaryOrange,
        unselectedItemColor: AppTheme.mutedText,
        backgroundColor: AppTheme.backgroundWhite,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Devis',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            label: 'Messages',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.star_outline_rounded),
            label: 'Avis',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}