import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/devis.dart';
import '../models/metier.dart';
import 'supabase_service.dart';

/// Service d'accès à la table Supabase `public.devis` pour l'espace client.
class DevisService {
  DevisService({SupabaseClient? client}) : _overrideClient = client;

  static const String _table = 'devis';

  final SupabaseClient? _overrideClient;

  SupabaseClient get _client => _overrideClient ?? SupabaseService.client;

  /// Récupère tous les devis du client connecté (du plus récent au plus ancien),
  /// enrichis avec les informations de l'artisan, ses métiers et la demande.
  Future<List<Devis>> getDevisByClient(String clientId) async {
    try {
      final rows = await _client
          .from(_table)
          .select()
          .eq('client_id', clientId)
          .order('date_creation', ascending: false);

      final devisList = (rows as List)
          .map((row) => Devis.fromJson(Map<String, dynamic>.from(row as Map)))
          .toList();

      if (devisList.isEmpty) return devisList;

      final artisanIds = devisList
          .map((d) => d.artisanId)
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      final demandeIds = devisList
          .map((d) => d.demandeId)
          .whereType<int>()
          .toSet()
          .toList();

      final futures = <Future<List<dynamic>>>[
        if (artisanIds.isNotEmpty)
          _client
              .from('utilisateurs')
              .select('id, nom, ville, photo_profil')
              .inFilter('id', artisanIds)
        else
          Future.value(const []),
        if (artisanIds.isNotEmpty)
          _client
              .from('artisan_metiers')
              .select('artisan_id, metier_id')
              .inFilter('artisan_id', artisanIds)
        else
          Future.value(const []),
        _client.from('metiers').select('id_metier, nom_metier'),
        if (demandeIds.isNotEmpty)
          _client
              .from('demandes')
              .select('id_demande, description')
              .inFilter('id_demande', demandeIds)
        else
          Future.value(const []),
      ];

      final results = await Future.wait<List<dynamic>>(futures);

      final userById = <String, Map<String, dynamic>>{};
      for (final row in results[0]) {
        final map = Map<String, dynamic>.from(row as Map);
        userById[map['id'].toString()] = map;
      }

      final metierNameById = <int, String>{};
      for (final row in results[2]) {
        final m = Metier.fromJson(Map<String, dynamic>.from(row as Map));
        if (m.nomMetier.isNotEmpty) {
          metierNameById[m.idMetier] = m.nomMetier;
        }
      }

      final metiersByArtisan = <String, List<String>>{};
      for (final row in results[1]) {
        final map = Map<String, dynamic>.from(row as Map);
        final artisanId = map['artisan_id'].toString();
        final metierId = _asInt(map['metier_id']);
        final nomMetier = metierNameById[metierId];
        if (nomMetier != null) {
          metiersByArtisan.putIfAbsent(artisanId, () => []).add(nomMetier);
        }
      }

      final demandeDescById = <int, String>{};
      for (final row in results[3]) {
        final map = Map<String, dynamic>.from(row as Map);
        final id = _asInt(map['id_demande']);
        final desc = (map['description'] ?? '').toString().trim();
        if (desc.isNotEmpty) {
          demandeDescById[id] = desc;
        }
      }

      return devisList.map((d) {
        final user = userById[d.artisanId];
        final nom = _formatFullName(user);
        final metiers = metiersByArtisan[d.artisanId];
        final photo = (user?['photo_profil'] as String?)?.trim();
        final ville = (user?['ville'] as String?)?.trim();
        return d.copyWith(
          nomArtisan: nom.isEmpty ? 'Artisan' : nom,
          metierArtisan:
              (metiers == null || metiers.isEmpty) ? null : metiers.join(' • '),
          photoArtisan: (photo == null || photo.isEmpty) ? null : photo,
          villeArtisan: (ville == null || ville.isEmpty) ? null : ville,
          demandeDescription:
              d.demandeId != null ? demandeDescById[d.demandeId!] : null,
        );
      }).toList();
    } on PostgrestException catch (e) {
      throw Exception('Impossible de charger les devis : ${e.message}');
    } catch (_) {
      throw Exception('Erreur inattendue lors du chargement des devis.');
    }
  }

  /// Passe le statut du devis à `accepte`.
  Future<void> accepterDevis(Devis devis) =>
      _updateStatut(devis, StatutDevis.accepte);

  /// Passe le statut du devis à `refuse`.
  Future<void> refuserDevis(Devis devis) =>
      _updateStatut(devis, StatutDevis.refuse);

  Future<void> _updateStatut(Devis devis, StatutDevis statut) async {
    final idDevis = devis.idDevis;
    if (idDevis == null) {
      throw Exception('Identifiant du devis manquant.');
    }
    final clientId = _client.auth.currentUser?.id;
    if (clientId == null) {
      throw Exception('Vous devez être connecté.');
    }

    try {
      await _client
          .from(_table)
          .update({'statut': statut.value})
          .eq('id_devis', idDevis)
          .eq('client_id', clientId);

      await _notifyArtisan(devis, statut);
    } on PostgrestException catch (e) {
      throw Exception(
        'Impossible de mettre à jour le devis (${statut.label}) : ${e.message}',
      );
    } catch (_) {
      throw Exception('Erreur inattendue lors de la mise à jour du devis.');
    }
  }

  Future<void> _notifyArtisan(Devis devis, StatutDevis statut) async {
    if (devis.demandeId == null || devis.artisanId.isEmpty) return;
    try {
      final verb = statut == StatutDevis.accepte ? 'accepté' : 'refusé';
      await _client.from('notifications').insert({
        'contenu': 'Votre devis "${devis.titre}" a été $verb par le client.',
        'lu': false,
        'demande_id': devis.demandeId,
        'artisan_id': devis.artisanId,
      });
    } catch (_) {
      // Notification non bloquante.
    }
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.parse(value.toString());
  }

  static String _formatFullName(Map<String, dynamic>? user) {
    if (user == null) return '';
    final prenom = (user['prenom'] ?? '').toString().trim();
    final nom = (user['nom'] ?? '').toString().trim();
    return [prenom, nom].where((p) => p.isNotEmpty).join(' ');
  }
}
