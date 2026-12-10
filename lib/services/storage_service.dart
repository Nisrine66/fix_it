// Service de stockage Supabase Storage (téléversement et récupération des photos de profil et pièces jointes).
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Service de gestion des fichiers (photos de profil) via Supabase Storage.
/// Toutes les méthodes lèvent une [Exception] avec un message en français.
class StorageService {
  /// Nom du bucket Supabase (modifiable ici).
  static const String avatarBucket = 'avatars';

  /// Accès paresseux au stockage (évite un crash si Supabase n'est pas initialisé).
  StorageFileApi get _bucket =>
      Supabase.instance.client.storage.from(avatarBucket);

  /// Envoie la photo de profil et retourne son URL publique.
  /// Chemin dans le bucket : `<userId>/avatar.<extension>` (écrase l'ancienne).
  Future<String> uploadProfileImage({
    required String userId,
    required Uint8List fileBytes,
    required String fileExtension,
  }) async {
    // Normalise l'extension (ex. ".JPG" → "jpg").
    final ext = fileExtension.replaceAll('.', '').toLowerCase();
    final path = '$userId/avatar.$ext';
    // "jpg" n'est pas un type MIME valide : le bon est "image/jpeg".
    final mime = ext == 'jpg' ? 'image/jpeg' : 'image/$ext';

    try {
      await _bucket.uploadBinary(
        path,
        fileBytes,
        fileOptions: FileOptions(upsert: true, contentType: mime),
      );

      // Le paramètre ?t= force le rafraîchissement du cache d'image.
      final url = _bucket.getPublicUrl(path);
      return '$url?t=${DateTime.now().millisecondsSinceEpoch}';
    } on StorageException catch (e) {
      throw Exception("Échec de l'envoi de la photo : ${e.message}");
    } catch (e) {
      throw Exception("Erreur inattendue lors de l'envoi de la photo.");
    }
  }

  /// Supprime une photo du bucket à partir de son chemin (ex. `userId/avatar.jpg`).
  Future<void> deleteProfileImage(String filePath) async {
    try {
      await _bucket.remove([filePath]);
    } on StorageException catch (e) {
      throw Exception('Impossible de supprimer la photo : ${e.message}');
    } catch (e) {
      throw Exception('Erreur inattendue lors de la suppression de la photo.');
    }
  }

  /// Extrait le chemin dans le bucket depuis une URL publique
  /// (ex. `.../avatars/uid/avatar.jpg?t=123` → `uid/avatar.jpg`).
  /// Retourne `null` si l'URL ne correspond pas au bucket.
  static String? pathFromPublicUrl(String url) {
    final marker = '/$avatarBucket/';
    final i = url.indexOf(marker);
    if (i == -1) return null;
    return url.substring(i + marker.length).split('?').first;
  }
}