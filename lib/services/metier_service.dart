import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/metier.dart';
import 'supabase_service.dart';

/// Service de gestion dynamique des métiers (`public.metiers` et `public.artisan_metiers`).
class MetierService {
  MetierService({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  SupabaseClient get _client => _overrideClient ?? SupabaseService.client;

  /// Charge la liste des métiers triés par nom.
  Future<List<Metier>> fetchAll() async {
    final rows = await _client
        .from('metiers')
        .select('id_metier, nom_metier')
        .order('nom_metier');

    return [
      for (final row in rows as List<dynamic>)
        Metier.fromMap(Map<String, dynamic>.from(row as Map)),
    ];
  }

  /// Crée un métier s'il n'existe pas encore (comparaison insensible à la casse),
  /// ou retourne le métier existant.
  Future<Metier> createOrGet(String rawName) async {
    final cleanName = rawName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanName.isEmpty) {
      throw Exception('Le nom du métier ne peut pas être vide.');
    }

    final existing = await fetchAll();
    final targetLower = cleanName.toLowerCase();
    for (final m in existing) {
      if (m.nomMetier.trim().toLowerCase() == targetLower) {
        return m;
      }
    }

    try {
      final inserted = await _client
          .from('metiers')
          .insert({'nom_metier': cleanName})
          .select('id_metier, nom_metier')
          .single();
      return Metier.fromMap(Map<String, dynamic>.from(inserted));
    } on PostgrestException catch (e) {
      // En cas de création concurrente (code 23505), on relit le métier existant.
      if (e.code == '23505') {
        final refreshed = await fetchAll();
        for (final m in refreshed) {
          if (m.nomMetier.trim().toLowerCase() == targetLower) {
            return m;
          }
        }
      }
      rethrow;
    }
  }

  /// Associe un métier à un artisan sans créer de doublon.
  Future<void> linkToArtisan({
    required String artisanId,
    required int metierId,
  }) async {
    try {
      await _client.from('artisan_metiers').insert({
        'artisan_id': artisanId,
        'metier_id': metierId,
      });
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
    }
  }
}
