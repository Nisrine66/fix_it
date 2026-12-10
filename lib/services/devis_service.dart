// Service d'accès aux données pour la gestion des devis entre clients et artisans.
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/devis.dart';

/// Service d'accès à la table Supabase `devis`.
/// Toutes les méthodes lèvent une [Exception] avec un message explicite.
class DevisService {
  /// Accès paresseux : évite un crash si Supabase n'est pas encore initialisé
  /// tant qu'on n'appelle pas le service.
  SupabaseClient get _client => Supabase.instance.client;

  static const String _table = 'devis';

  /// Récupère les devis d'un client, du plus récent au plus ancien.
  /// La jointure `artisans(nom, metier)` suppose une table `artisans`
  /// liée par `id_artisan` ; adapte-la à ton schéma si besoin.
  Future<List<Devis>> getDevisByClient(String idClient) async {
    try {
      final data = await _client
          .from(_table)
          .select('*, artisans(nom, metier)')
          .eq('id_client', idClient)
          .order('date_creation', ascending: false);

      return (data as List)
          .map((row) => Devis.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw Exception('Impossible de charger les devis : ${e.message}');
    } catch (e) {
      throw Exception('Erreur inattendue lors du chargement des devis.');
    }
  }

  /// Passe le statut du devis à "Accepté".
  Future<void> accepterDevis(int idDevis) =>
      _updateStatut(idDevis, StatutDevis.accepte);

  /// Passe le statut du devis à "Refusé".
  Future<void> refuserDevis(int idDevis) =>
      _updateStatut(idDevis, StatutDevis.refuse);

  Future<void> _updateStatut(int idDevis, StatutDevis statut) async {
    try {
      await _client
          .from(_table)
          .update({'statut': statut.value}).eq('id_devis', idDevis);
    } on PostgrestException catch (e) {
      throw Exception(
          'Impossible de mettre à jour le devis (${statut.value}) : ${e.message}');
    } catch (e) {
      throw Exception('Erreur inattendue lors de la mise à jour du devis.');
    }
  }
}