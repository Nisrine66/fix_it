import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/auth_error_mapper.dart';
import '../models/utilisateur.dart';
import 'metier_service.dart';
import 'storage_service.dart';
import 'supabase_service.dart';

/// Résultat d'une inscription via Supabase.
class AuthSignUpResult {
  const AuthSignUpResult({
    required this.utilisateur,
    required this.emailConfirmationRequired,
  });

  final Utilisateur utilisateur;
  final bool emailConfirmationRequired;
}

/// Résultat d'une connexion via Supabase.
class AuthSignInResult {
  const AuthSignInResult({required this.utilisateur});

  final Utilisateur utilisateur;
}

/// Service d'authentification Supabase (inscription, connexion, profils utilisateurs).
class AuthService {
  AuthService({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient get _client => _overrideClient ?? SupabaseService.client;

  /// Inscrit un utilisateur via Supabase Auth en transmettant les données du profil
  /// dans `raw_user_meta_data`. Le trigger PostgreSQL crée automatiquement
  /// le profil dans `utilisateurs`, `clients`/`artisans` et `artisan_metiers`
  /// dès que l'email est confirmé.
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
    try {
      final cleanEmail = email.trim();
      final cleanNom = nom.trim();
      final cleanPrenom = prenom.trim();
      final cleanTelephone = telephone.trim();
      final cleanVille = ville.trim();
      final cleanCin = cin.trim().toUpperCase();
      final cleanCustomProfession = customProfession?.trim();
      final autreMetier =
          (role == 'artisan' &&
                  cleanCustomProfession != null &&
                  cleanCustomProfession.isNotEmpty)
              ? cleanCustomProfession
              : null;

      final metadata = <String, dynamic>{
        'nom': cleanNom,
        'prenom': cleanPrenom,
        'role': role,
        'ville': cleanVille,
        'cin': cleanCin,
        'telephone': cleanTelephone,
        'sexe': sexe,
        if (role == 'artisan') 'selected_professions': selectedProfessions,
        'autre_metier': ?autreMetier,
      };

      final authResponse = await _client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: metadata,
      );

      final user = authResponse.user;
      if (user == null) {
        throw const AppAuthException(
          'Impossible de créer le compte pour le moment.',
        );
      }

      // Lorsque la confirmation email est activée, Supabase retourne un user
      // avec `identities` vide si l'adresse email est déjà enregistrée.
      if (user.identities != null && user.identities!.isEmpty) {
        throw const AppAuthException(
          'Un compte existe déjà avec cette adresse email.',
        );
      }

      if (authResponse.session == null) {
        throw const AppAuthException(
          'La confirmation par email est encore activée dans Supabase Dashboard '
          '(Authentication > Providers > Email > Confirm email).',
        );
      }

      String? uploadedPhotoUrl;
      if (profileImageBytes != null && profileImageBytes.isNotEmpty) {
        try {
          final storage = StorageService(client: _client);
          uploadedPhotoUrl = await storage.uploadProfileImage(
            userId: user.id,
            fileBytes: profileImageBytes,
            fileExtension: profileImageExtension,
          );
          await _client
              .from('utilisateurs')
              .update({'photo_profil': uploadedPhotoUrl}).eq('id', user.id);
        } catch (e) {
          throw AppAuthException(
            "Impossible d'enregistrer la photo de profil : ${e.toString().replaceFirst('Exception: ', '')}",
          );
        }
      }

      if (role == 'artisan' && autreMetier != null && autreMetier.isNotEmpty) {
        final metierService = MetierService(client: _client);
        final metier = await metierService.createOrGet(autreMetier);
        await metierService.linkToArtisan(
          artisanId: user.id,
          metierId: metier.idMetier,
        );
      }

      final profileData = await _client
          .from('utilisateurs')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      final utilisateur = profileData != null
          ? Utilisateur.fromJson(Map<String, dynamic>.from(profileData))
          : Utilisateur(
              id: user.id,
              nom: cleanNom,
              prenom: cleanPrenom,
              role: role,
              ville: cleanVille,
              cin: cleanCin,
              telephone: cleanTelephone,
              sexe: sexe,
              photoProfil: uploadedPhotoUrl,
            );

      return AuthSignUpResult(
        utilisateur: utilisateur,
        emailConfirmationRequired: false,
      );
    } catch (error) {
      throw AppAuthException(AuthErrorMapper.map(error));
    }
  }

  /// Connecte un utilisateur via Supabase Auth puis récupère son profil dans `utilisateurs`.
  Future<AuthSignInResult> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AppAuthException('Email ou mot de passe incorrect.');
      }

      final profileData = await _client
          .from('utilisateurs')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (profileData == null) {
        throw const AppAuthException(
          'Connexion réussie, mais le profil utilisateur est introuvable.',
        );
      }

      return AuthSignInResult(
        utilisateur: Utilisateur.fromJson(
          Map<String, dynamic>.from(profileData),
        ),
      );
    } catch (error) {
      throw AppAuthException(AuthErrorMapper.map(error));
    }
  }

  /// Récupère le profil de l'utilisateur actuellement connecté, ou `null`
  /// si aucune session active n'est trouvée.
  Future<Utilisateur?> getCurrentUtilisateur() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final profileData = await _client
        .from('utilisateurs')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (profileData == null) return null;

    return Utilisateur.fromJson(Map<String, dynamic>.from(profileData));
  }

  /// Envoie un email de réinitialisation de mot de passe via Supabase Auth.
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } catch (error) {
      throw AppAuthException(AuthErrorMapper.map(error));
    }
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
