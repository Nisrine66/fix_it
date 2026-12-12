import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../models/message.dart';
import '../../../services/message_service.dart';

// ─── Palette ────────────────────────────────────────────────────────────────
const Color _kBackground = Color(0xFFF7F8FA);
const Color _kBorder = Color(0xFFEAECEF);
const Color _kPrimary = Color(0xFFF26522);
const Color _kPrimaryLight = Color(0xFFFFF3EC);
const Color _kTextDark = Color(0xFF1F2933);
const Color _kTextGrey = Color(0xFF6B7280);
const Color _kFieldBg = Color(0xFFF3F4F6);
const Color _kOnline = Color(0xFF2E7D32);

// Colonnes de la table `artisans` (à adapter à ton schéma).
const String _artNom = 'nom';
const String _artMetier = 'metier';
const String _artPhoto = 'photo_profile';

const String _mockClientId = 'client-demo';

// ─── Helpers ────────────────────────────────────────────────────────────────

bool get _supabaseReady {
  try {
    Supabase.instance.client;
    return true;
  } catch (_) {
    return false;
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

String _hhmm(DateTime d) {
  final l = d.toLocal();
  return '${_two(l.hour)}:${_two(l.minute)}';
}

/// Heure si aujourd'hui, "Hier", sinon jj/mm.
String _listTime(DateTime d) {
  final l = d.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(l.year, l.month, l.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return _hhmm(l);
  if (diff == 1) return 'Hier';
  return '${_two(l.day)}/${_two(l.month)}';
}

/// Artisan avec qui le client discute.
class _Contact {
  final String id;
  final String nom;
  final String metier;
  final String? photo;
  final bool enLigne;

  const _Contact({
    required this.id,
    required this.nom,
    required this.metier,
    this.photo,
    this.enLigne = false,
  });
}

/// Avatar circulaire (photo ou initiale) avec indicateur "en ligne" optionnel.
class _Avatar extends StatelessWidget {
  final String nom;
  final String? photo;
  final double radius;
  final bool online;

  const _Avatar({
    required this.nom,
    this.photo,
    this.radius = 26,
    this.online = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photo != null && photo!.isNotEmpty;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: _kPrimaryLight,
          backgroundImage: hasPhoto ? NetworkImage(photo!) : null,
          child: hasPhoto
              ? null
              : Text(
            nom.isNotEmpty ? nom[0].toUpperCase() : '?',
            style: TextStyle(
                color: _kPrimary,
                fontWeight: FontWeight.bold,
                fontSize: radius * 0.75),
          ),
        ),
        if (online)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: _kOnline,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  VUE 1 : LISTE DES CONVERSATIONS
// ════════════════════════════════════════════════════════════════════════════

/// Page "Messages".
/// - Sans [idArtisan] : affiche la liste des conversations.
/// - Avec [idArtisan] : ouvre directement la discussion avec cet artisan.
class MessagesPage extends StatefulWidget {
  final bool useMockData;

  // Paramètres optionnels pour ouvrir directement une discussion.
  final String? idArtisan;
  final String? nomArtisan;
  final String? metierArtisan;
  final String? photoArtisan;
  final int? idDemande;

  const MessagesPage({
    super.key,
    this.useMockData = false,
    this.idArtisan,
    this.nomArtisan,
    this.metierArtisan,
    this.photoArtisan,
    this.idDemande,
  });

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final _service = MessageService();
  final _searchCtrl = TextEditingController();

  late final bool _mock;
  late final String? _userId;

  bool _loading = true;
  String _query = '';

  List<_Contact> _contacts = [];
  Map<String, List<Message>> _messagesByContact = {};

  @override
  void initState() {
    super.initState();
    // Mode démo : explicite, ou automatique si Supabase n'est pas prêt.
    _mock = widget.useMockData || !_supabaseReady;
    _userId = _mock ? _mockClientId : Supabase.instance.client.auth.currentUser?.id;

    if (widget.idArtisan == null) _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ─── Données ──────────────────────────────────────────────────────────────

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);

    if (_mock) {
      await Future.delayed(const Duration(milliseconds: 300));
      _loadMock();
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      final uid = _userId;
      if (uid == null) throw Exception('Vous devez être connecté.');

      final messages = await _service.getUserMessages(uid);

      // Regroupe les messages par interlocuteur.
      final grouped = <String, List<Message>>{};
      for (final m in messages) {
        final other = m.idExpediteur == uid ? m.idDestinataire : m.idExpediteur;
        grouped.putIfAbsent(other, () => []).add(m);
      }

      final infos = await _service.getArtisansInfo(grouped.keys.toList());
      final contacts = grouped.keys.map((id) {
        final info = infos[id];
        return _Contact(
          id: id,
          nom: (info?[_artNom] as String?) ?? 'Artisan',
          metier: (info?[_artMetier] as String?) ?? '',
          photo: info?[_artPhoto] as String?,
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        _messagesByContact = grouped;
        _contacts = contacts;
      });
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _loadMock() {
    final now = DateTime.now();
    Message m(String from, String to, String text, Duration ago, {bool lu = true}) =>
        Message(
          contenu: text,
          dateMessage: now.subtract(ago),
          idExpediteur: from,
          idDestinataire: to,
          lu: lu,
        );

    _contacts = const [
      _Contact(
          id: 'artisan-1',
          nom: 'Ahmed Bennani',
          metier: 'Plombier',
          enLigne: true),
      _Contact(id: 'artisan-2', nom: 'Karim Tazi', metier: 'Électricien'),
      _Contact(
          id: 'artisan-3',
          nom: 'Rachid Mansouri',
          metier: 'Menuisier',
          enLigne: true),
    ];

    _messagesByContact = {
      'artisan-1': [
        m(_mockClientId, 'artisan-1', 'Bonjour, vous êtes disponible demain ?',
            const Duration(hours: 3)),
        m('artisan-1', _mockClientId, 'Bonjour ! Oui, je peux passer vers 10h.',
            const Duration(hours: 2, minutes: 40), lu: false),
        m('artisan-1', _mockClientId, "J'apporte le matériel nécessaire pour la fuite.",
            const Duration(minutes: 25), lu: false),
      ],
      'artisan-2': [
        m(_mockClientId, 'artisan-2', "J'ai besoin de changer le disjoncteur.",
            const Duration(days: 1, hours: 4)),
        m('artisan-2', _mockClientId, 'Je vous envoie un devis dans la soirée.',
            const Duration(days: 1, hours: 2)),
      ],
      'artisan-3': [
        m('artisan-3', _mockClientId, "L'armoire sera prête vendredi, inchallah.",
            const Duration(days: 3), lu: false),
      ],
    };
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.red.shade600,
      ));
  }

  Future<void> _openChat(_Contact c) async {
    final uid = _userId;
    if (uid == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatDetailPage(
          currentUserId: uid,
          idArtisan: c.id,
          nomArtisan: c.nom,
          metierArtisan: c.metier,
          photoArtisan: c.photo,
          enLigne: c.enLigne,
          useMockData: _mock,
          mockMessages: _mock ? _messagesByContact[c.id] : null,
          // En mode démo, on remonte les nouveaux messages pour l'aperçu.
          onMockChanged: (list) => _messagesByContact[c.id] = list,
        ),
      ),
    );

    // Au retour : rafraîchit les aperçus / compteurs.
    if (!mounted) return;
    if (_mock) {
      // Les messages ont été lus dans la discussion.
      setState(() {
        _messagesByContact[c.id] = [
          for (final m in _messagesByContact[c.id] ?? <Message>[])
            m.idExpediteur == c.id ? m.copyWith(lu: true) : m,
        ];
      });
    } else {
      _load();
    }
  }

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Vue 2 directe : un artisan est passé en paramètre.
    if (widget.idArtisan != null) {
      final uid = _userId;
      if (uid == null) {
        return const Scaffold(
          body: Center(child: Text('Vous devez être connecté.')),
        );
      }
      return ChatDetailPage(
        currentUserId: uid,
        idArtisan: widget.idArtisan!,
        nomArtisan: widget.nomArtisan ?? 'Artisan',
        metierArtisan: widget.metierArtisan ?? '',
        photoArtisan: widget.photoArtisan,
        idDemande: widget.idDemande,
        useMockData: _mock,
        mockMessages: _mock ? <Message>[] : null,
      );
    }

    return Scaffold(
      backgroundColor: _kBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Text('Messages',
            style: TextStyle(
                color: _kTextDark, fontWeight: FontWeight.bold, fontSize: 18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kBorder),
        ),
      ),
      body: Column(
        children: [
          _buildSearch(),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        decoration: InputDecoration(
          hintText: 'Rechercher un artisan...',
          hintStyle: const TextStyle(color: _kTextGrey, fontSize: 14),
          prefixIcon: const Icon(Icons.search, color: _kTextGrey),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: _kBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: _kPrimary),
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _kPrimary));
    }

    // Conversations filtrées, triées par date du dernier message.
    final items = _contacts.where((c) {
      final hasMessages = (_messagesByContact[c.id] ?? []).isNotEmpty;
      return hasMessages && c.nom.toLowerCase().contains(_query);
    }).toList()
      ..sort((a, b) {
        final da = _messagesByContact[a.id]!.last.dateMessage;
        final db = _messagesByContact[b.id]!.last.dateMessage;
        return db.compareTo(da);
      });

    return RefreshIndicator(
      color: _kPrimary,
      onRefresh: _load,
      child: items.isEmpty
          ? ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Icon(Icons.chat_bubble_outline, size: 60, color: _kTextGrey),
          SizedBox(height: 12),
          Center(
            child: Text('Aucune conversation',
                style: TextStyle(
                    color: _kTextGrey,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      )
          : ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildConversationCard(items[i]),
        ),
      ),
    );
  }

  Widget _buildConversationCard(_Contact c) {
    final msgs = _messagesByContact[c.id]!;
    final last = msgs.last;
    final unread =
        msgs.where((m) => m.idDestinataire == _userId && !m.lu).length;
    final fromMe = last.idExpediteur == _userId;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openChat(c),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _kBorder),
          ),
          child: Row(
            children: [
              _Avatar(nom: c.nom, photo: c.photo, online: c.enLigne),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nom,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: _kTextDark)),
                    if (c.metier.isNotEmpty)
                      Text(c.metier,
                          style: const TextStyle(color: _kTextGrey, fontSize: 12.5)),
                    const SizedBox(height: 4),
                    Text(
                      fromMe ? 'Vous : ${last.contenu}' : last.contenu,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: unread > 0 ? _kTextDark : _kTextGrey,
                        fontWeight:
                        unread > 0 ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_listTime(last.dateMessage),
                      style: const TextStyle(color: _kTextGrey, fontSize: 12)),
                  const SizedBox(height: 8),
                  if (unread > 0)
                    Container(
                      padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      constraints: const BoxConstraints(minWidth: 22),
                      decoration: const BoxDecoration(
                          color: _kPrimary, shape: BoxShape.rectangle,
                          borderRadius: BorderRadius.all(Radius.circular(12))),
                      child: Text('$unread',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold)),
                    )
                  else
                    const SizedBox(height: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  VUE 2 : ÉCRAN DE DISCUSSION
// ════════════════════════════════════════════════════════════════════════════

class ChatDetailPage extends StatefulWidget {
  final String currentUserId;
  final String idArtisan;
  final String nomArtisan;
  final String metierArtisan;
  final String? photoArtisan;
  final bool enLigne;
  final int? idDemande;

  /// Mode démo : liste locale interactive (aucun appel Supabase).
  final bool useMockData;
  final List<Message>? mockMessages;
  final ValueChanged<List<Message>>? onMockChanged;

  const ChatDetailPage({
    super.key,
    required this.currentUserId,
    required this.idArtisan,
    required this.nomArtisan,
    this.metierArtisan = '',
    this.photoArtisan,
    this.enLigne = false,
    this.idDemande,
    this.useMockData = false,
    this.mockMessages,
    this.onMockChanged,
  });

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  final _service = MessageService();
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  late List<Message> _mockList;
  Stream<List<Message>>? _stream;

  int _lastCount = -1;
  bool _markingRead = false;

  static const _mockReplies = [
    "D'accord, merci !",
    'Je passe vous voir demain matin.',
    'Pas de souci, je m\'en occupe.',
    'Parfait, à bientôt.',
  ];
  int _replyIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.useMockData) {
      _mockList = List.of(widget.mockMessages ?? const []);
      _scrollToBottom(animate: false);
    } else {
      _stream = _service.streamMessages(
        currentUserId: widget.currentUserId,
        otherUserId: widget.idArtisan,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ─── Logique ──────────────────────────────────────────────────────────────

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(max,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      } else {
        _scroll.jumpTo(max);
      }
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.red.shade600,
      ));
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return; // rien à envoyer

    final message = Message(
      contenu: text,
      dateMessage: DateTime.now(),
      idExpediteur: widget.currentUserId,
      idDestinataire: widget.idArtisan,
      idDemande: widget.idDemande,
    );

    _controller.clear();

    if (widget.useMockData) {
      setState(() => _mockList.add(message));
      widget.onMockChanged?.call(_mockList);
      _scrollToBottom();
      _simulateReply();
      return;
    }

    try {
      await _service.envoyerMessage(message);
      _scrollToBottom();
    } catch (e) {
      // Remet le texte pour que l'utilisateur puisse réessayer.
      _controller.text = text;
      _snack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  /// Réponse automatique de l'artisan (mode démo uniquement).
  void _simulateReply() {
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      final reply = Message(
        contenu: _mockReplies[_replyIndex++ % _mockReplies.length],
        dateMessage: DateTime.now(),
        idExpediteur: widget.idArtisan,
        idDestinataire: widget.currentUserId,
        lu: true,
      );
      setState(() => _mockList.add(reply));
      widget.onMockChanged?.call(_mockList);
      _scrollToBottom();
    });
  }

  /// Marque comme lus les messages entrants (appelé quand le flux en contient).
  Future<void> _markRead() async {
    if (_markingRead) return;
    _markingRead = true;
    try {
      await _service.marquerCommeLu(
        currentUserId: widget.currentUserId,
        otherUserId: widget.idArtisan,
      );
    } catch (_) {
      // Non bloquant.
    } finally {
      _markingRead = false;
    }
  }

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _kTextDark),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Row(
          children: [
            _Avatar(
              nom: widget.nomArtisan,
              photo: widget.photoArtisan,
              radius: 18,
              online: widget.enLigne,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.nomArtisan,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: _kTextDark,
                          fontWeight: FontWeight.bold,
                          fontSize: 16)),
                  if (widget.metierArtisan.isNotEmpty)
                    Text(widget.metierArtisan,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _kTextGrey, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kBorder),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _buildMessagesArea()),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildMessagesArea() {
    // Mode démo : liste locale.
    if (widget.useMockData) return _buildMessagesList(_mockList);

    // Mode connecté : flux temps réel.
    return StreamBuilder<List<Message>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                snapshot.error.toString().replaceFirst('Exception: ', ''),
                textAlign: TextAlign.center,
                style: const TextStyle(color: _kTextGrey),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: _kPrimary));
        }

        final messages = snapshot.data!;

        // Scroll auto quand un nouveau message arrive.
        if (messages.length != _lastCount) {
          final first = _lastCount == -1;
          _lastCount = messages.length;
          _scrollToBottom(animate: !first);
        }

        // Marque les messages entrants comme lus.
        final hasUnread = messages.any(
                (m) => m.idDestinataire == widget.currentUserId && !m.lu);
        if (hasUnread) WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());

        return _buildMessagesList(messages);
      },
    );
  }

  Widget _buildMessagesList(List<Message> messages) {
    if (messages.isEmpty) {
      return const Center(
        child: Text('Commencez la discussion 👋',
            style: TextStyle(color: _kTextGrey)),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      itemBuilder: (_, i) {
        final m = messages[i];
        return _buildBubble(m, m.idExpediteur == widget.currentUserId);
      },
    );
  }

  Widget _buildBubble(Message m, bool isMine) {
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: Radius.circular(isMine ? 16 : 4),
      bottomRight: Radius.circular(isMine ? 4 : 16),
    );

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints:
        BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        child: Column(
          crossAxisAlignment:
          isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMine ? _kPrimary : Colors.white,
                borderRadius: radius,
                border: isMine ? null : Border.all(color: _kBorder),
              ),
              child: Text(
                m.contenu,
                style: TextStyle(
                  color: isMine ? Colors.white : _kTextDark,
                  fontSize: 14.5,
                  height: 1.3,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(_hhmm(m.dateMessage),
                style: const TextStyle(color: _kTextGrey, fontSize: 10.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Color(0x14000000), blurRadius: 8, offset: Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Écrire un message...',
                    hintStyle: const TextStyle(color: _kTextGrey, fontSize: 14),
                    filled: true,
                    fillColor: _kFieldBg,
                    contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _send,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                      color: _kPrimary, shape: BoxShape.circle),
                  child:
                  const Icon(Icons.send_rounded, color: Colors.white, size: 22),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}