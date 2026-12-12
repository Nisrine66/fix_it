import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Service de gestion des fichiers via Supabase Storage (photos de profil).
class StorageService {
  StorageService({SupabaseClient? client}) : _overrideClient = client;

  static const String avatarBucket = 'avatars';

  final SupabaseClient? _overrideClient;

  SupabaseClient get _client => _overrideClient ?? SupabaseService.client;

  StorageFileApi get _bucket => _client.storage.from(avatarBucket);

  /// Téléverse la photo de profil de l'utilisateur et retourne son URL publique
  /// avec un paramètre de version pour contourner le cache local.
  Future<String> uploadProfileImage({
    required String userId,
    required Uint8List fileBytes,
    required String fileExtension,
  }) async {
    final cleanExt = fileExtension.replaceAll('.', '').trim().toLowerCase();
    final ext = cleanExt.isEmpty ? 'jpg' : cleanExt;
    final path = '$userId/avatar.$ext';
    final mime = (ext == 'jpg' || ext == 'jpeg') ? 'image/jpeg' : 'image/$ext';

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
    } catch (_) {
      throw Exception("Erreur inattendue lors de l'envoi de la photo.");
    }
  }

  /// Supprime une photo de profil depuis son chemin dans le bucket `avatars`.
  Future<void> deleteProfileImage(String filePath) async {
    try {
      await _bucket.remove([filePath]);
    } on StorageException catch (e) {
      throw Exception('Impossible de supprimer la photo : ${e.message}');
    } catch (_) {
      throw Exception('Erreur inattendue lors de la suppression de la photo.');
    }
  }

  /// Extrait le chemin relatif dans le bucket depuis une URL publique Supabase.
  static String? pathFromPublicUrl(String url) {
    final marker = '/$avatarBucket/';
    final index = url.indexOf(marker);
    if (index == -1) return null;
    return url.substring(index + marker.length).split('?').first;
  }
}
