import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fix_it/models/demande.dart';

/// Création, lecture et mise à jour des demandes par leur propriétaire.
class DemandeService {
  DemandeService({SupabaseClient? client}) : _clientForce = client;

  final SupabaseClient? _clientForce;

  SupabaseClient get _client {
    final force = _clientForce;
    if (force != null) return force;
    try {
      return Supabase.instance.client;
    } catch (_) {
      throw Exception('Supabase n\'est pas initialisé.');
    }
  }

  String _idConnecte() {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw Exception('Vous devez être connecté.');
    }
    return id;
  }

  /// Demandes du client connecté, de la plus récente à la plus ancienne.
  Future<List<Demande>> listerMesDemandes() {
    return _appeler(() async {
      final clientId = await _idClientConnecte();
      final rows = await _client
          .from('demandes')
          .select(
            'id_demande, date_demande, date_intervention, statut, description, artisan_id, client_id',
          )
          .eq('client_id', clientId)
          .order('date_demande', ascending: false);
      return [
        for (final row in rows)
          Demande.fromMap(Map<String, dynamic>.from(row as Map)),
      ];
    });
  }

  /// Met à jour une demande encore en attente appartenant à l'artisan connecté.
  ///
  /// Le résultat n'est considéré comme enregistré que si Supabase retourne
  /// effectivement la ligne mise à jour.
  Future<Demande> changerStatutParArtisan({
    required int idDemande,
    required String statut,
  }) async {
    if (statut != Demande.enCours && statut != Demande.refusee) {
      throw ArgumentError.value(
        statut,
        'statut',
        'Statut de décision invalide.',
      );
    }

    final artisanId = _idConnecte();
    final rows = await _client
        .from('demandes')
        .update({'statut': statut})
        .eq('id_demande', idDemande)
        .eq('artisan_id', artisanId)
        .eq('statut', Demande.enAttente)
        .select(
          'id_demande, date_demande, date_intervention, statut, description, artisan_id, client_id',
        );

    if (rows.isEmpty) {
      final existing = await _client
          .from('demandes')
          .select('statut')
          .eq('id_demande', idDemande)
          .eq('artisan_id', artisanId)
          .maybeSingle();
      if (existing == null) {
        throw StateError(
          'Aucune demande accessible trouvée pour cet artisan. '
          'Vérifiez son identifiant et les règles RLS de lecture.',
        );
      }

      final currentStatus = existing['statut']?.toString() ?? 'inconnu';
      if (currentStatus != Demande.enAttente) {
        throw StateError(
          'Cette demande n’est plus en attente (statut actuel : '
          '$currentStatus).',
        );
      }
      throw StateError(
        'Supabase n’a modifié aucune ligne. Vérifiez les règles RLS '
        'autorisant cet artisan à modifier la demande.',
      );
    }
    if (rows.length > 1) {
      throw StateError(
        'Plusieurs demandes ont été modifiées pour cet identifiant.',
      );
    }

    return Demande.fromMap(Map<String, dynamic>.from(rows.single));
  }

  /// Enregistre une notification destinée au client lié à une décision confirmée.
  ///
  /// L'appelant ne doit appeler cette méthode qu'après une mise à jour réussie.
  Future<void> notifierClientDecision(Demande demande) async {
    final contenu = switch (demande.statut) {
      Demande.enCours => 'Votre demande a été acceptée par l’artisan.',
      Demande.refusee => 'Votre demande a été refusée par l’artisan.',
      _ => throw ArgumentError.value(
        demande.statut,
        'demande.statut',
        'Seules les décisions finales peuvent être notifiées.',
      ),
    };

    final existing = await _client
        .from('notifications')
        .select('id_notification')
        .eq('demande_id', demande.idDemande)
        .eq('client_id', demande.clientId)
        .eq('contenu', contenu)
        .limit(1)
        .maybeSingle();
    if (existing != null) return;

    await _client.from('notifications').insert({
      'contenu': contenu,
      'lu': false,
      'demande_id': demande.idDemande,
      'client_id': demande.clientId,
    });
  }

  /// Insert dans `demandes` (statut `en_attente`) puis une notification
  /// pour l'artisan. Si la notification échoue, la demande est retirée.
  Future<Demande> creerDemande({
    required String artisanId,
    required String description,
    required DateTime dateIntervention,
  }) {
    return _appeler(() async {
      final texte = description.trim();
      if (artisanId.isEmpty) {
        throw Exception('Artisan manquant.');
      }
      if (texte.isEmpty) {
        throw Exception('Décrivez votre demande.');
      }
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final chosenDay = DateTime(
        dateIntervention.year,
        dateIntervention.month,
        dateIntervention.day,
      );
      if (chosenDay.isBefore(today)) {
        throw Exception("La date d'intervention ne peut pas être passée.");
      }
      final dateIso =
          '${chosenDay.year.toString().padLeft(4, '0')}-${chosenDay.month.toString().padLeft(2, '0')}-${chosenDay.day.toString().padLeft(2, '0')}';

      final clientId = await _idClientConnecte();
      await _verifierArtisan(artisanId);
      final inseree = await _client
          .from('demandes')
          .insert({
            'description': texte,
            'statut': Demande.enAttente,
            'artisan_id': artisanId,
            'client_id': clientId,
            'date_intervention': dateIso,
          })
          .select(
            'id_demande, date_demande, date_intervention, statut, description, artisan_id, client_id',
          )
          .single();
      final demande = Demande.fromMap(Map<String, dynamic>.from(inseree));

      try {
        await _notifierArtisan(demande, clientId);
      } catch (_) {
        // Nettoyage si la notification échoue afin d'éviter une demande orpheline.
        try {
          await _client
              .from('notifications')
              .delete()
              .eq('demande_id', demande.idDemande);
          await _client
              .from('demandes')
              .delete()
              .eq('id_demande', demande.idDemande)
              .eq('client_id', clientId);
        } catch (_) {}
        rethrow;
      }
      return demande;
    });
  }

  /// Annule seulement une demande `en_attente`.
  /// Retire d'abord les lignes qui pointent vers elle, puis la demande.
  Future<void> annulerDemande(int idDemande) {
    return _appeler(() async {
      final clientId = await _idClientConnecte();
      final ligne = await _client
          .from('demandes')
          .select(
            'id_demande, date_demande, statut, description, artisan_id, client_id',
          )
          .eq('id_demande', idDemande)
          .eq('client_id', clientId)
          .maybeSingle();
      if (ligne == null) {
        throw Exception('Demande introuvable.');
      }
      final demande = Demande.fromMap(ligne);
      if (!demande.peutAnnuler) {
        throw Exception('Seule une demande en attente peut être annulée.');
      }

      // Ces trois tables référencent demandes.id_demande : on nettoie si RLS l'autorise.
      for (final table in const ['evaluations', 'messages', 'notifications']) {
        try {
          await _client.from(table).delete().eq('demande_id', idDemande);
        } on PostgrestException catch (_) {}
      }
      await _client
          .from('demandes')
          .delete()
          .eq('id_demande', idDemande)
          .eq('client_id', clientId);
    });
  }

  /// `demandes.client_id` pointe vers `clients.id`, pas vers `utilisateurs.id`.
  /// Pour un client, les deux identifiants sont le même uuid.
  Future<String> _idClientConnecte() async {
    final authId = _idConnecte();
    final ligne = await _client
        .from('clients')
        .select('id')
        .eq('id', authId)
        .maybeSingle();
    if (ligne == null) {
      throw Exception('Profil client introuvable.');
    }
    return ligne['id'].toString();
  }

  /// `demandes.artisan_id` et `notifications.artisan_id` pointent vers `artisans.id`.
  Future<void> _verifierArtisan(String artisanId) async {
    final ligne = await _client
        .from('artisans')
        .select('id')
        .eq('id', artisanId)
        .maybeSingle();
    if (ligne == null) {
      throw Exception('Artisan introuvable.');
    }
  }

  Future<void> _notifierArtisan(Demande demande, String clientId) async {
    // Le nom est sur `utilisateurs`. `clients` ne contient que id et code_postal.
    final profil = await _client
        .from('utilisateurs')
        .select('nom')
        .eq('id', clientId)
        .maybeSingle();
    final nom = (profil?['nom'] as String?)?.trim();
    final contenu = (nom == null || nom.isEmpty)
        ? 'Nouvelle demande'
        : 'Nouvelle demande de $nom';

    // Notification pour l'artisan : client_id reste vide.
    // Le client est déjà lié par demandes.client_id.
    await _client.from('notifications').insert({
      'contenu': contenu,
      'lu': false,
      'demande_id': demande.idDemande,
      'artisan_id': demande.artisanId,
    });
  }

  Future<T> _appeler<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (erreur) {
      throw Exception(erreur.message);
    }
  }
}
