
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Service de gestion des fichiers via Supabase Storage.
class StorageService {
  static const String avatarBucket = 'avatars';

  StorageFileApi get _bucket =>
      Supabase.instance.client.storage.from(avatarBucket);

  /// Envoie la photo de profil et retourne son URL publique.
  Future<String> uploadProfileImage({
    required String userId,
    required Uint8List fileBytes,
    required String fileExtension,
  }) async {
    final ext = fileExtension.replaceAll('.', '').toLowerCase();
    final path = '$userId/avatar.$ext';
    final mime = ext == 'jpg' ? 'image/jpeg' : 'image/$ext';

    try {
      await _bucket.uploadBinary(
        path,
        fileBytes,
        fileOptions: FileOptions(
          upsert: true,
          contentType: mime,
        ),
      );

      final url = _bucket.getPublicUrl(path);
      return '$url?t=${DateTime.now().millisecondsSinceEpoch}';
    } on StorageException catch (e) {
      throw Exception("Échec de l'envoi de la photo : ${e.message}");
    } catch (e) {
      throw Exception("Erreur inattendue lors de l'envoi de la photo.");
    }
  }

  /// Supprime une photo de profil.
  Future<void> deleteProfileImage(String filePath) async {
    try {
      await _bucket.remove([filePath]);
    } on StorageException catch (e) {
      throw Exception('Impossible de supprimer la photo : ${e.message}');
    } catch (e) {
      throw Exception('Erreur inattendue lors de la suppression de la photo.');
    }
  }

  /// Extrait le chemin depuis une URL publique.
  static String? pathFromPublicUrl(String url) {
    final marker = '/$avatarBucket/';
    final i = url.indexOf(marker);

    if (i == -1) return null;

    return url.substring(i + marker.length).split('?').first;
  }
}
