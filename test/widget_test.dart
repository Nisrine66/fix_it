import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fix_it/app.dart';
import 'package:fix_it/core/constants/app_constants.dart';
import 'package:fix_it/core/errors/auth_error_mapper.dart';
import 'package:fix_it/core/routes/app_routes.dart';
import 'package:fix_it/core/theme/app_theme.dart';
import 'package:fix_it/core/utils/form_validators.dart';
import 'package:fix_it/features/auth/screens/login_screen.dart';
import 'package:fix_it/features/auth/screens/signup_screen.dart';
import 'package:fix_it/models/utilisateur.dart';
import 'package:fix_it/services/auth_service.dart';
import 'package:fix_it/shared/widgets/fix_it_logo.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({this.signInError, this.signUpError});

  final Object? signInError;
  final Object? signUpError;

  Map<String, dynamic>? lastSignUpPayload;
  String? lastSignInEmail;

  @override
  Future<AuthSignInResult> signIn({
    required String email,
    required String password,
  }) async {
    lastSignInEmail = email.trim();
    if (signInError != null) {
      throw signInError!;
    }
    return const AuthSignInResult(
      utilisateur: Utilisateur(
        id: 'user-uuid-123',
        nom: 'El Amrani',
        prenom: 'Youssef',
        role: 'artisan',
        ville: 'Casablanca',
        cin: 'AB123456',
        telephone: '0612345678',
        sexe: 'Homme',
      ),
    );
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String email,
    required String password,
    required String nom,
    required String prenom,
    required String role,
    required String telephone,
    required String ville,
    required String cin,
    required String sexe,
    List<String> selectedProfessions = const [],
    String? customProfession,
    Uint8List? profileImageBytes,
    String profileImageExtension = 'jpg',
  }) async {
    lastSignUpPayload = <String, dynamic>{
      'email': email.trim(),
      'nom': nom.trim(),
      'prenom': prenom.trim(),
      'role': role,
      'telephone': telephone.trim(),
      'ville': ville.trim(),
      'cin': cin.trim().toUpperCase(),
      'sexe': sexe,
      'selectedProfessions': selectedProfessions,
      'customProfession': customProfession,
    };

    if (signUpError != null) {
      throw signUpError!;
    }

    return AuthSignUpResult(
      utilisateur: Utilisateur(
        id: 'user-uuid-123',
        nom: nom.trim(),
        prenom: prenom.trim(),
        role: role,
        ville: ville.trim(),
        cin: cin.trim().toUpperCase(),
        telephone: telephone.trim(),
        sexe: sexe,
      ),
      emailConfirmationRequired: false,
    );
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}
}

Future<XFile?> _testProfileImagePicker() async => XFile.fromData(
  Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
    ),
  ),
  name: 'profile.png',
);

Future<void> _addRequiredProfilePhoto(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Ajouter une photo de profil'));
  await tester.tap(find.text('Ajouter une photo de profil'));
  await tester.pumpAndSettle();
}

void main() {
  group('FormValidators', () {
    test('validates required, email, password, names, phone, cin and city', () {
      expect(FormValidators.email(''), 'Ce champ est obligatoire.');
      expect(
        FormValidators.email('invalid-email'),
        'Veuillez saisir une adresse email valide.',
      );
      expect(FormValidators.email('test@fixit.ma'), isNull);

      expect(FormValidators.password(''), 'Ce champ est obligatoire.');
      expect(
        FormValidators.password('abc12'),
        'Le mot de passe doit contenir au moins 8 caractères.',
      );
      expect(
        FormValidators.password('abcdefgh'),
        'Le mot de passe doit contenir au moins une lettre et un chiffre.',
      );
      expect(
        FormValidators.password('12345678'),
        'Le mot de passe doit contenir au moins une lettre et un chiffre.',
      );
      expect(FormValidators.password('Secret123'), isNull);

      expect(
        FormValidators.lastName('Amrani2'),
        'Le nom ne doit pas contenir de chiffres.',
      );
      expect(FormValidators.lastName('El Amrani'), isNull);

      expect(
        FormValidators.firstName('Youssef9'),
        'Le prénom ne doit pas contenir de chiffres.',
      );
      expect(FormValidators.firstName('Youssef'), isNull);

      expect(
        FormValidators.phone('1234'),
        'Veuillez saisir un numéro de téléphone valide.',
      );
      expect(FormValidators.phone('06 12 34 56 78'), isNull);

      expect(
        FormValidators.cin('12345'),
        'Veuillez saisir un numéro de CIN valide (ex. AB123456).',
      );
      expect(FormValidators.cin('AB123456'), isNull);

      expect(
        FormValidators.city('Casa1'),
        'La ville ne doit pas contenir de chiffres.',
      );
      expect(FormValidators.city('Casablanca'), isNull);
    });
  });

  group('Fix It Auth UI & Supabase integration', () {
    testWidgets(
      'Login validates fields live, clears errors when valid, handles auth error and success',
      (WidgetTester tester) async {
        final failingAuth = _FakeAuthService(
          signInError: const AppAuthException(
            'Email ou mot de passe incorrect.',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: LoginScreen(authService: failingAuth),
          ),
        );

        expect(find.byType(FixItLogo), findsOneWidget);
        expect(find.text(AppConstants.loginSubtitle), findsOneWidget);

        // Bascule d'affichage du mot de passe.
        await tester.tap(find.byIcon(Icons.visibility_off_outlined));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

        // Erreurs sur champs vides.
        await tester.tap(find.text('Se connecter'));
        await tester.pump();
        expect(find.text('Ce champ est obligatoire.'), findsNWidgets(2));

        // Saisie invalide puis correction -> l'erreur disparaît immédiatement.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'bad-email',
        );
        await tester.pump();
        expect(
          find.text('Veuillez saisir une adresse email valide.'),
          findsOneWidget,
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'artisan@fixit.ma',
        );
        await tester.pump();
        expect(
          find.text('Veuillez saisir une adresse email valide.'),
          findsNothing,
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'),
          'Secret123',
        );
        await tester.pump();

        // Erreur d'authentification Supabase affichée proprement.
        await tester.tap(find.text('Se connecter'));
        await tester.pumpAndSettle();
        expect(find.text('Email ou mot de passe incorrect.'), findsOneWidget);

        // Connexion réussie avec redirection selon le rôle (artisan).
        final successAuth = _FakeAuthService();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              AppRoutes.artisanHome: (_) =>
                  const Scaffold(body: Text('Espace Artisan Test')),
              AppRoutes.clientHome: (_) =>
                  const Scaffold(body: Text('Espace Client Test')),
            },
            home: LoginScreen(
              key: const ValueKey<String>('login_success'),
              authService: successAuth,
            ),
          ),
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'youssef@fixit.ma',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'),
          'Secret123',
        );
        await tester.tap(find.text('Se connecter'));
        await tester.pumpAndSettle();

        expect(successAuth.lastSignInEmail, 'youssef@fixit.ma');
        expect(find.text('Espace Artisan Test'), findsOneWidget);
        expect(
          find.text(
            'Connexion réussie. Bienvenue Youssef El Amrani (artisan).',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Sign Up validates CIN, names without digits, password rules, Autre profession and submits to AuthService',
      (WidgetTester tester) async {
        final fakeAuth = _FakeAuthService();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            onGenerateRoute: AppRoutes.onGenerateRoute,
            home: SignUpScreen(
              authService: fakeAuth,
              imagePickerOverride: _testProfileImagePicker,
            ),
          ),
        );

        await _addRequiredProfilePhoto(tester);

        // Bascule Particulier / Artisan.
        await tester.tap(find.text('Particulier'));
        await tester.pumpAndSettle();
        expect(find.text('Votre travail'), findsNothing);

        await tester.tap(find.text('Artisan'));
        await tester.pumpAndSettle();
        expect(find.text('Votre travail'), findsOneWidget);

        // Sélection des métiers + Autre.
        await tester.ensureVisible(find.text('Peintre'));
        await tester.tap(find.text('Peintre'));
        await tester.ensureVisible(find.text('Plombier'));
        await tester.tap(find.text('Plombier'));
        await tester.ensureVisible(find.text('Autre'));
        await tester.tap(find.text('Autre'));
        await tester.pumpAndSettle();
        expect(find.text('Précisez votre métier'), findsOneWidget);

        // Sélection du sexe (sans emoji).
        await tester.ensureVisible(find.text('Homme'));
        await tester.tap(find.text('Homme'));
        await tester.pump();

        // Validation en direct d'un nom contenant des chiffres puis correction.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nom'),
          'El Amrani 99',
        );
        await tester.pump();
        expect(
          find.text('Le nom ne doit pas contenir de chiffres.'),
          findsOneWidget,
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nom'),
          'El Amrani',
        );
        await tester.pump();
        expect(
          find.text('Le nom ne doit pas contenir de chiffres.'),
          findsNothing,
        );

        // Validation CIN invalide puis correction.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'CIN'),
          '123',
        );
        await tester.pump();
        expect(
          find.text('Veuillez saisir un numéro de CIN valide (ex. AB123456).'),
          findsOneWidget,
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'CIN'),
          'ab123456',
        );
        await tester.pump();
        expect(
          find.text('Veuillez saisir un numéro de CIN valide (ex. AB123456).'),
          findsNothing,
        );

        // Remplissage complet.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Précisez votre métier'),
          'Menuisier',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Prénom'),
          'Youssef',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'youssef@fixit.ma',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Téléphone'),
          '0612345678',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Ville'),
          'Casablanca',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'),
          'Secret123',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirmer le mot de passe'),
          'Secret123',
        );

        await tester.ensureVisible(find.text('S\'inscrire'));
        await tester.tap(find.text('S\'inscrire'));
        await tester.pumpAndSettle();

        expect(fakeAuth.lastSignUpPayload, isNotNull);
        expect(fakeAuth.lastSignUpPayload!['role'], 'artisan');
        expect(fakeAuth.lastSignUpPayload!['cin'], 'AB123456');
        expect(fakeAuth.lastSignUpPayload!['customProfession'], 'Menuisier');
        expect(
          fakeAuth.lastSignUpPayload!['selectedProfessions'],
          containsAll(['Peintre', 'Plombier']),
        );
      },
    );

    testWidgets(
      'Sign Up displays Supabase error and completes direct signup without email verification message',
      (WidgetTester tester) async {
        final errorSignUpAuth = _FakeAuthService(
          signUpError: const AppAuthException(
            'Ce numéro de CIN est déjà associé à un autre compte.',
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey<String>('app_signup_error'),
            theme: AppTheme.lightTheme,
            onGenerateRoute: AppRoutes.onGenerateRoute,
            home: SignUpScreen(
              authService: errorSignUpAuth,
              imagePickerOverride: _testProfileImagePicker,
            ),
          ),
        );

        await _addRequiredProfilePhoto(tester);
        await tester.tap(find.text('Particulier'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Femme'));
        await tester.tap(find.text('Femme'));
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nom'),
          'Bennani',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Prénom'),
          'Salma',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'salma@fixit.ma',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Téléphone'),
          '0612345679',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'CIN'),
          'CD654321',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Ville'),
          'Rabat',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'),
          'Secret123',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirmer le mot de passe'),
          'Secret123',
        );

        await tester.ensureVisible(find.text('S\'inscrire'));
        await tester.tap(find.text('S\'inscrire'));
        await tester.pumpAndSettle();
        expect(
          find.text('Ce numéro de CIN est déjà associé à un autre compte.'),
          findsOneWidget,
        );

        final directSignUpAuth = _FakeAuthService();
        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey<String>('app_signup_direct'),
            theme: AppTheme.lightTheme,
            onGenerateRoute: AppRoutes.onGenerateRoute,
            home: SignUpScreen(
              authService: directSignUpAuth,
              imagePickerOverride: _testProfileImagePicker,
            ),
          ),
        );

        await _addRequiredProfilePhoto(tester);
        await tester.tap(find.text('Particulier'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Femme'));
        await tester.tap(find.text('Femme'));
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nom'),
          'Bennani',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Prénom'),
          'Salma',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'salma@fixit.ma',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Téléphone'),
          '0612345679',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'CIN'),
          'CD654321',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Ville'),
          'Rabat',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'),
          'Secret123',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirmer le mot de passe'),
          'Secret123',
        );

        await tester.ensureVisible(find.text('S\'inscrire'));
        await tester.tap(find.text('S\'inscrire'));
        await tester.pumpAndSettle();
        expect(
          find.text('Compte créé et profil enregistré avec succès.'),
          findsOneWidget,
        );
        expect(
          find.textContaining('confirmer votre adresse email'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Sign Up profile photo replaces camera icon completely and supports cancel, replace and delete',
      (WidgetTester tester) async {
        final firstPng = Uint8List.fromList(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
          ),
        );
        final secondPng = Uint8List.fromList(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC',
          ),
        );

        var step = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SignUpScreen(
              imagePickerOverride: () async {
                step++;
                if (step == 1) {
                  return XFile.fromData(firstPng, name: 'avatar_1.png');
                }
                if (step == 2) {
                  return null;
                }
                return XFile.fromData(secondPng, name: 'avatar_2.png');
              },
            ),
          ),
        );

        expect(find.byIcon(Icons.camera_alt_rounded), findsOneWidget);

        await tester.tap(find.text('Ajouter une photo de profil'));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.camera_alt_rounded), findsNothing);
        expect(find.text('Changer'), findsOneWidget);
        expect(find.text('Supprimer'), findsOneWidget);

        await tester.tap(find.text('Changer'));
        await tester.pumpAndSettle();
        final afterCancel = tester.widget<Image>(
          find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage),
        );
        expect((afterCancel.image as MemoryImage).bytes, firstPng);

        await tester.tap(find.text('Changer'));
        await tester.pumpAndSettle();
        final afterReplace = tester.widget<Image>(
          find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage),
        );
        expect((afterReplace.image as MemoryImage).bytes, secondPng);

        await tester.tap(find.text('Supprimer'));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.camera_alt_rounded), findsOneWidget);
      },
    );

    testWidgets(
      'App navigation Login <-> Sign Up renders cleanly on compact and large Android screens',
      (WidgetTester tester) async {
        for (final size in const [Size(320, 568), Size(800, 1280)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(const FixItApp());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.ensureVisible(find.text('S\'inscrire'));
          await tester.tap(find.text('S\'inscrire'));
          await tester.pumpAndSettle();
          expect(find.text('Créer un compte'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.ensureVisible(find.text('Se connecter'));
          await tester.tap(find.text('Se connecter'));
          await tester.pumpAndSettle();
          expect(find.text(AppConstants.loginSubtitle), findsOneWidget);
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );
  });
}
