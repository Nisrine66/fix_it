import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Exception applicative contenant un message lisible en français.
class AppAuthException implements Exception {
  const AppAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Convertit les exceptions Supabase Auth / Postgrest / réseau en messages clairs en français.
class AuthErrorMapper {
  const AuthErrorMapper._();

  static String map(Object error) {
    if (error is AppAuthException) {
      return error.message;
    }

    if (error is AuthException) {
      return _mapAuthException(error);
    }

    if (error is PostgrestException) {
      return _mapPostgrestException(error);
    }

    if (error is SocketException) {
      return 'Impossible de se connecter au serveur. Vérifiez votre connexion internet.';
    }

    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('network')) {
      return 'Erreur réseau. Vérifiez votre connexion internet et réessayez.';
    }

    return 'Une erreur inattendue est survenue. Veuillez réessayer.';
  }

  static String _mapAuthException(AuthException error) {
    final msg = error.message.toLowerCase();

    if (msg.contains('invalid login credentials')) {
      return 'Email ou mot de passe incorrect.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Veuillez confirmer votre adresse email avant de vous connecter.';
    }
    if (msg.contains('already registered') ||
        msg.contains('already been registered') ||
        msg.contains('user already exists')) {
      return 'Un compte existe déjà avec cette adresse email.';
    }
    if (msg.contains('invalid email') ||
        msg.contains('unable to validate email')) {
      return 'Veuillez saisir une adresse email valide.';
    }
    if (msg.contains('password')) {
      return 'Le mot de passe ne respecte pas les règles de sécurité requises.';
    }
    if (msg.contains('rate limit') || msg.contains('too many requests')) {
      return 'Trop de tentatives effectuées. Veuillez patienter quelques instants.';
    }
    if (msg.contains('signup is disabled')) {
      return 'Les inscriptions sont temporairement désactivées.';
    }

    return error.message.isNotEmpty
        ? error.message
        : 'Erreur d\'authentification Supabase.';
  }

  static String _mapPostgrestException(PostgrestException error) {
    final code = error.code;
    final msg = error.message.toLowerCase();

    if (code == '23505') {
      if (msg.contains('cin')) {
        return 'Ce numéro de CIN est déjà associé à un autre compte.';
      }
      if (msg.contains('telephone')) {
        return 'Ce numéro de téléphone est déjà associé à un autre compte.';
      }
      return 'Ces informations existent déjà dans la base de données.';
    }

    if (code == '42501') {
      return 'Action refusée par les règles de sécurité (RLS).';
    }

    if (code == '23503') {
      return 'Référence invalide lors de l\'enregistrement du profil.';
    }

    if (code == '22P02') {
      return 'Format de donnée invalide lors de l\'enregistrement.';
    }

    return error.message.isNotEmpty
        ? 'Erreur base de données : ${error.message}'
        : 'Impossible d\'enregistrer les données sur Supabase.';
  }
}
