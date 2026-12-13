import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../artisan_data.dart';

/// Messagerie de l'artisan.
///
/// Dans le schéma, un message appartient à une **demande** (`demande_id`) et
/// n'a pas de destinataire ni de colonne « lu » : une conversation = une
/// demande, donc un client. Le compteur de messages non lus n'est donc pas
/// disponible.
class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final _key = GlobalKey<AsyncViewState<List<Map<String, dynamic>>>>();
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    try {
      // RLS limite déjà les événements aux messages visibles par l'artisan.
      _channel = db
          .channel('conversations_${requireUid()}')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'messages',
            callback: (_) => _key.currentState?.reload(),
          )
          .subscribe();
    } catch (_) {/* temps réel indisponible : pull-to-refresh reste actif */}
  }

  @override
  void dispose() {
    final ch = _channel;
    if (ch != null) db.removeChannel(ch);
    super.dispose();
  }

  /// Une conversation par demande : celles qui ont des messages, plus les
  /// demandes acceptées (pour pouvoir démarrer la discussion).
  Future<List<Map<String, dynamic>>> _load() async {
    final demandes = await db
        .from('demandes')
        .select()
        .eq('artisan_id', requireUid())
        .order('date_demande', ascending: false);
    if (demandes.isEmpty) return [];

    final ids = demandes.map((d) => d['id_demande']).toList();
    final msgs = await db
        .from('messages')
        .select()
        .inFilter('demande_id', ids)
        .order('date_message', ascending: false);
    final lastByDemande = <dynamic, Map<String, dynamic>>{};
    for (final m in msgs) {
      lastByDemande.putIfAbsent(m['demande_id'], () => m);
    }

    final users = await fetchUsers(demandes.map((d) => d['client_id']));
    final convs = <Map<String, dynamic>>[];
    for (final d in demandes) {
      final last = lastByDemande[d['id_demande']];
      final accepted = demandeKind(d['statut']) == StatusKind.inProgress;
      if (last == null && !accepted) continue;
      convs.add(<String, dynamic>{
        ...d,
        '_client': users[d['client_id']],
        '_last': last,
      });
    }
    convs.sort((a, b) {
      final da = parseDate((a['_last'] as Map?)?['date_message'] ?? a['date_demande']);
      final dbb = parseDate((b['_last'] as Map?)?['date_message'] ?? b['date_demande']);
      return (dbb ?? DateTime(0)).compareTo(da ?? DateTime(0));
    });
    return convs;
  }

  @override
  Widget build(BuildContext context) {
    final me = requireUid();
    return Scaffold(
      backgroundColor: kBg,
      appBar: artisanAppBar('Messages'),
      body: AsyncView<List<Map<String, dynamic>>>(
        key: _key,
        load: _load,
        isEmpty: (d) => d.isEmpty,
        emptyIcon: Icons.chat_bubble_outline,
        emptyText: 'Aucune conversation',
        builder: (context, convs, reload) => ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: convs.length,
          separatorBuilder: (_, _) => const Divider(height: 1, indent: 76),
          itemBuilder: (_, i) {
            final c = convs[i];
            final p = c['_client'] as Map<String, dynamic>?;
            final last = c['_last'] as Map<String, dynamic>?;
            return Container(
              color: Colors.white,
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: UserAvatar(
                    url: p?['photo_profil'] as String?,
                    name: userName(p),
                    radius: 26),
                title: Text(userName(p),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  last == null
                      ? 'Démarrer la conversation'
                      : '${last['sender_id'] == me ? 'Vous : ' : ''}${last['contenu'] ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: last == null
                    ? null
                    : Text(fmtTime(last['date_message']),
                        style: const TextStyle(
                            fontSize: 12, color: Colors.black54)),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ChatPage(
                            demandeId: c['id_demande'] as int, client: p)),
                  );
                  await reload();
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Conversation liée à une demande : bulles, saisie, envoi, temps réel
/// (Supabase `stream`, filtré sur `demande_id`).
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.demandeId, this.client});
  final int demandeId;
  final Map<String, dynamic>? client;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _input = TextEditingController();
  late final String _me = requireUid();
  late final Stream<List<Map<String, dynamic>>> _stream = db
      .from('messages')
      .stream(primaryKey: ['id_message'])
      .eq('demande_id', widget.demandeId)
      .order('date_message', ascending: false); // plus récent en premier
  bool _sending = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await db.from('messages').insert({
        'demande_id': widget.demandeId,
        'sender_id': _me,
        'contenu': text,
      });
      _input.clear();
    } catch (e) {
      if (mounted) showSnack(context, 'Envoi impossible : $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.client;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Row(children: [
          UserAvatar(
              url: p?['photo_profil'] as String?,
              name: userName(p),
              radius: 18),
          const SizedBox(width: 10),
          Text(userName(p),
              style: const TextStyle(color: Colors.black87, fontSize: 17)),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: _stream,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(child: Text('Erreur : ${snap.error}'));
              }
              if (!snap.hasData) {
                return const Center(
                    child: CircularProgressIndicator(color: kOrange));
              }
              final msgs = snap.data!;
              if (msgs.isEmpty) {
                return const Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Aucun message. Dites bonjour',
                        style: TextStyle(color: Colors.black54),
                      ),
                      SizedBox(width: 6),
                      Icon(
                        Icons.waving_hand_rounded,
                        size: 18,
                        color: kOrange,
                      ),
                    ],
                  ),
                );
              }
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: msgs.length,
                itemBuilder: (_, i) {
                  final m = msgs[i];
                  return _Bubble(
                      text: m['contenu']?.toString() ?? '',
                      time: fmtTime(m['date_message']),
                      mine: m['sender_id'] == _me);
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Votre message…',
                    filled: true,
                    fillColor: kBg,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              CircleAvatar(
                backgroundColor: kOrange,
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white, size: 20),
                  onPressed: _sending ? null : _send,
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.time, required this.mine});
  final String text;
  final String time;
  final bool mine;
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: mine ? kOrange : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text,
                style: TextStyle(color: mine ? Colors.white : Colors.black87)),
            const SizedBox(height: 2),
            Text(time,
                style: TextStyle(
                    fontSize: 10,
                    color: mine ? Colors.white70 : Colors.black45)),
          ],
        ),
      ),
    );
  }
}
