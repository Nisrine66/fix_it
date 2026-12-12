// Service d'accès aux données et temps réel pour la table `messages` liés aux demandes.
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/message.dart';

/// Service de messagerie (temps réel) basé sur la table Supabase `messages`.
/// Les erreurs sont converties en [Exception] avec un message en français.
class MessageService {
  /// Accès paresseux : évite un crash si Supabase n'est pas initialisé.
  SupabaseClient get _client => Supabase.instance.client;

  static const String _table = 'messages';

  // Table des artisans (pour afficher nom / métier / photo) — à adapter.
  static const String _artisansTable = 'artisans';
  static const String _artisanIdColumn = 'id';

  /// Flux temps réel des messages échangés entre deux utilisateurs.
  /// Le filtrage se fait côté client (le `stream` Supabase ne supporte
  /// pas de filtre `or`).
  Stream<List<Message>> streamMessages({
    required String currentUserId,
    required String otherUserId,
  }) async* {
    try {
      final stream = _client
          .from(_table)
          .stream(primaryKey: ['id_message'])
          .order('date_message', ascending: true);

      await for (final rows in stream) {
        yield rows
            .map((row) => Message.fromJson(row))
            .where((m) =>
        (m.idExpediteur == currentUserId &&
            m.idDestinataire == otherUserId) ||
            (m.idExpediteur == otherUserId &&
                m.idDestinataire == currentUserId))
            .toList();
      }
    } on PostgrestException catch (e) {
      throw Exception('Impossible de charger les messages : ${e.message}');
    } catch (e) {
      throw Exception('Erreur inattendue lors du chargement des messages.');
    }
  }

  /// Insère un nouveau message.
  Future<void> envoyerMessage(Message message) async {
    try {
      await _client.from(_table).insert(message.toJson());
    } on PostgrestException catch (e) {
      throw Exception("Échec de l'envoi du message : ${e.message}");
    } catch (e) {
      throw Exception("Erreur inattendue lors de l'envoi du message.");
    }
  }

  /// Marque comme lus les messages reçus de [otherUserId] et non encore lus.
  Future<void> marquerCommeLu({
    required String currentUserId,
    required String otherUserId,
  }) async {
    try {
      await _client
          .from(_table)
          .update({'lu': true})
          .eq('id_expediteur', otherUserId)
          .eq('id_destinataire', currentUserId)
          .eq('lu', false);
    } on PostgrestException catch (e) {
      throw Exception('Impossible de marquer les messages comme lus : ${e.message}');
    } catch (e) {
      throw Exception('Erreur inattendue lors de la mise à jour des messages.');
    }
  }

  // ─── Méthodes utilitaires pour la liste des conversations ────────────────

  /// Tous les messages envoyés ou reçus par l'utilisateur (du plus ancien au plus récent).
  Future<List<Message>> getUserMessages(String userId) async {
    try {
      final data = await _client
          .from(_table)
          .select()
          .or('id_expediteur.eq.$userId,id_destinataire.eq.$userId')
          .order('date_message', ascending: true);
      return (data as List)
          .map((row) => Message.fromJson(row as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw Exception('Impossible de charger les conversations : ${e.message}');
    } catch (e) {
      throw Exception('Erreur inattendue lors du chargement des conversations.');
    }
  }

  /// Infos des artisans (clé = id) : colonnes brutes de la table `artisans`.
  Future<Map<String, Map<String, dynamic>>> getArtisansInfo(
      List<String> ids) async {
    if (ids.isEmpty) return {};
    try {
      final data = await _client
          .from(_artisansTable)
          .select()
          .inFilter(_artisanIdColumn, ids);
      return {
        for (final row in (data as List))
          (row as Map<String, dynamic>)[_artisanIdColumn].toString(): row,
      };
    } on PostgrestException catch (e) {
      throw Exception('Impossible de charger les artisans : ${e.message}');
    } catch (e) {
      throw Exception('Erreur inattendue lors du chargement des artisans.');
    }
  }
}