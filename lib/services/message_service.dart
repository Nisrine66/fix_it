import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/message.dart';
import '../models/metier.dart';
import 'supabase_service.dart';

/// Service de messagerie temps réel basé sur les tables `demandes` et `messages`.
///
/// Dans le schéma Fix It, chaque fil de discussion est rattaché à une
/// intervention (`demande_id`) et chaque message stocke `sender_id`.
class MessageService {
  MessageService({SupabaseClient? client}) : _overrideClient = client;

  static const String _messagesTable = 'messages';
  static const String _demandesTable = 'demandes';

  final SupabaseClient? _overrideClient;

  SupabaseClient get _client => _overrideClient ?? SupabaseService.client;

  /// Charge toutes les conversations actives du client connecté.
  ///
  /// Sont incluses : toutes les demandes qui contiennent au moins un message,
  /// ainsi que les demandes acceptées (`en_cours`) pour démarrer la discussion.
  Future<List<ClientConversation>> getConversations(String clientId) async {
    try {
      final demandeRows = await _client
          .from(_demandesTable)
          .select(
            'id_demande, date_demande, statut, description, artisan_id, client_id',
          )
          .eq('client_id', clientId)
          .order('date_demande', ascending: false);

      final demandes = (demandeRows as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();

      if (demandes.isEmpty) return const [];

      final demandeIds = demandes.map((d) => _asInt(d['id_demande'])).toList();
      final artisanIds = demandes
          .map((d) => d['artisan_id'].toString())
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      final results = await Future.wait<List<dynamic>>([
        _client
            .from(_messagesTable)
            .select('id_message, date_message, contenu, demande_id, sender_id')
            .inFilter('demande_id', demandeIds)
            .order('date_message', ascending: true),
        if (artisanIds.isNotEmpty)
          _client
              .from('utilisateurs')
              .select('id, nom, ville, photo_profil')
              .inFilter('id', artisanIds)
        else
          Future.value(const []),
        if (artisanIds.isNotEmpty)
          _client
              .from('artisans')
              .select('id, disponibilite')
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
      ]);

      final messagesByDemande = <int, List<Message>>{};
      for (final row in results[0]) {
        final msg = Message.fromJson(Map<String, dynamic>.from(row as Map));
        messagesByDemande.putIfAbsent(msg.demandeId, () => []).add(msg);
      }

      final userById = <String, Map<String, dynamic>>{};
      for (final row in results[1]) {
        final map = Map<String, dynamic>.from(row as Map);
        userById[map['id'].toString()] = map;
      }

      final dispoByArtisan = <String, bool>{};
      for (final row in results[2]) {
        final map = Map<String, dynamic>.from(row as Map);
        dispoByArtisan[map['id'].toString()] = map['disponibilite'] == true;
      }

      final metierById = <int, String>{};
      for (final row in results[4]) {
        final m = Metier.fromJson(Map<String, dynamic>.from(row as Map));
        if (m.nomMetier.isNotEmpty) {
          metierById[m.idMetier] = m.nomMetier;
        }
      }

      final metiersByArtisan = <String, List<String>>{};
      for (final row in results[3]) {
        final map = Map<String, dynamic>.from(row as Map);
        final artisanId = map['artisan_id'].toString();
        final nomMetier = metierById[_asInt(map['metier_id'])];
        if (nomMetier != null) {
          metiersByArtisan.putIfAbsent(artisanId, () => []).add(nomMetier);
        }
      }

      final conversations = <ClientConversation>[];
      for (final d in demandes) {
        final demandeId = _asInt(d['id_demande']);
        final statut = (d['statut'] ?? '').toString();
        final msgs = messagesByDemande[demandeId] ?? const <Message>[];

        // On affiche les demandes acceptées ou celles qui ont déjà des messages.
        if (msgs.isEmpty && statut != 'en_cours') continue;

        final artisanId = d['artisan_id'].toString();
        final user = userById[artisanId];
        final nomArtisan = _formatFullName(user);
        final metiers = metiersByArtisan[artisanId] ?? const <String>[];
        final photo = (user?['photo_profil'] as String?)?.trim();
        final ville = (user?['ville'] as String?)?.trim();
        final rawDate = d['date_demande']?.toString();

        conversations.add(
          ClientConversation(
            demandeId: demandeId,
            demandeDescription: (d['description'] ?? '').toString().trim(),
            demandeStatut: statut,
            dateDemande: rawDate != null
                ? DateTime.tryParse(rawDate)?.toLocal() ?? DateTime.now()
                : DateTime.now(),
            artisanId: artisanId,
            nomArtisan: nomArtisan.isEmpty ? 'Artisan' : nomArtisan,
            metierArtisan: metiers.join(' • '),
            photoArtisan: (photo == null || photo.isEmpty) ? null : photo,
            villeArtisan: (ville == null || ville.isEmpty) ? null : ville,
            enLigne: dispoByArtisan[artisanId] ?? false,
            lastMessage: msgs.isEmpty ? null : msgs.last,
            messageCount: msgs.length,
          ),
        );
      }

      conversations.sort((a, b) => b.lastActivity.compareTo(a.lastActivity));
      return conversations;
    } on PostgrestException catch (e) {
      throw Exception('Impossible de charger les conversations : ${e.message}');
    } catch (_) {
      throw Exception(
        'Erreur inattendue lors du chargement des conversations.',
      );
    }
  }

  /// Trouve l'identifiant de demande le plus pertinent entre [clientId] et [artisanId]
  /// lorsque la discussion est ouverte sans `idDemande`.
  Future<int?> findDemandeIdForArtisan({
    required String clientId,
    required String artisanId,
  }) async {
    try {
      final rows = await _client
          .from(_demandesTable)
          .select('id_demande, statut, date_demande')
          .eq('client_id', clientId)
          .eq('artisan_id', artisanId)
          .order('date_demande', ascending: false);

      final list = (rows as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      if (list.isEmpty) return null;

      final enCours = list.where((r) => r['statut'] == 'en_cours').toList();
      final chosen = enCours.isNotEmpty ? enCours.first : list.first;
      return _asInt(chosen['id_demande']);
    } on PostgrestException catch (e) {
      throw Exception(
        'Impossible de retrouver la demande associée : ${e.message}',
      );
    }
  }

  /// Flux temps réel des messages d'une demande (`demande_id`).
  Stream<List<Message>> streamMessages(int demandeId) {
    return _client
        .from(_messagesTable)
        .stream(primaryKey: ['id_message'])
        .eq('demande_id', demandeId)
        .order('date_message', ascending: true)
        .map((rows) => rows.map(Message.fromJson).toList());
  }

  /// Envoie un message dans `public.messages` et notifie l'artisan si possible.
  Future<Message> envoyerMessage({
    required int demandeId,
    required String senderId,
    required String contenu,
    String? artisanId,
  }) async {
    final text = contenu.trim();
    if (text.isEmpty) {
      throw Exception('Le message ne peut pas être vide.');
    }

    try {
      final inserted = await _client
          .from(_messagesTable)
          .insert({
            'demande_id': demandeId,
            'sender_id': senderId,
            'contenu': text,
          })
          .select('id_message, date_message, contenu, demande_id, sender_id')
          .single();

      if (artisanId != null && artisanId.isNotEmpty) {
        await _notifyArtisan(
          demandeId: demandeId,
          senderId: senderId,
          artisanId: artisanId,
        );
      }

      return Message.fromJson(Map<String, dynamic>.from(inserted));
    } on PostgrestException catch (e) {
      throw Exception("Échec de l'envoi du message : ${e.message}");
    } catch (_) {
      throw Exception("Erreur inattendue lors de l'envoi du message.");
    }
  }

  /// Écoute temps réel des nouveaux messages pour rafraîchir la liste des conversations.
  RealtimeChannel subscribeToMessages({
    required String userId,
    required void Function() onNewMessage,
  }) {
    return _client
        .channel('client_messages_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: _messagesTable,
          callback: (_) => onNewMessage(),
        )
        .subscribe();
  }

  Future<void> unsubscribe(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }

  Future<void> _notifyArtisan({
    required int demandeId,
    required String senderId,
    required String artisanId,
  }) async {
    try {
      final profil = await _client
          .from('utilisateurs')
          .select('nom')
          .eq('id', senderId)
          .maybeSingle();
      final nom = (profil?['nom'] as String?)?.trim();
      final contenu = (nom == null || nom.isEmpty)
          ? 'Nouveau message d\'un client'
          : 'Nouveau message de $nom';

      await _client.from('notifications').insert({
        'contenu': contenu,
        'lu': false,
        'demande_id': demandeId,
        'artisan_id': artisanId,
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
