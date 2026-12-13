import 'package:material_ui/material_ui.dart';

import 'package:fix_it/shared/widgets/fix_it_logo.dart';
import 'package:fix_it/shared/widgets/user_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/evaluation.dart';
import '../../../models/message.dart';
import '../../../services/message_service.dart';
import '../../../services/supabase_service.dart';

const Color _kOnline = Color(0xFF1E8E5A);

String _two(int n) => n.toString().padLeft(2, '0');

String _hhmm(DateTime d) {
  final l = d.toLocal();
  return '${_two(l.hour)}:${_two(l.minute)}';
}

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

String _dayHeaderLabel(DateTime d) {
  final l = d.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(l.year, l.month, l.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return "Aujourd'hui";
  if (diff == 1) return 'Hier';
  return '${_two(l.day)}/${_two(l.month)}/${l.year}';
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.nom,
    this.photo,
    this.radius = 25,
    this.online = false,
  });

  final String nom;
  final String? photo;
  final double radius;
  final bool online;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ProfileAvatar(
          url: photo,
          radius: radius,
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
//  VUE 1 : LISTE DES CONVERSATIONS RÉELLES (SUPABASE)
// ════════════════════════════════════════════════════════════════════════════

/// Page "Messages" du client.
///
/// - Sans [idArtisan] ni [idDemande] : affiche les conversations du client
///   connecté (demandes acceptées ou comportant déjà des messages).
/// - Avec [idArtisan] / [idDemande] : ouvre directement la discussion liée.
class MessagesPage extends StatefulWidget {
  const MessagesPage({
    super.key,
    this.idArtisan,
    this.nomArtisan,
    this.metierArtisan,
    this.photoArtisan,
    this.idDemande,
    this.messageService,
  });

  final String? idArtisan;
  final String? nomArtisan;
  final String? metierArtisan;
  final String? photoArtisan;
  final int? idDemande;
  final MessageService? messageService;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  late final MessageService _service = widget.messageService ?? MessageService();
  final TextEditingController _searchCtrl = TextEditingController();

  RealtimeChannel? _channel;
  List<ClientConversation> _conversations = const [];
  bool _loading = true;
  bool _unauthenticated = false;
  String? _error;
  String _query = '';

  int? _resolvedDemandeId;
  bool _resolvingDirect = false;

  String? get _currentUserId => SupabaseService.isInitialized
      ? SupabaseService.client.auth.currentUser?.id
      : null;

  bool get _isDirectMode =>
      widget.idArtisan != null || widget.idDemande != null;

  @override
  void initState() {
    super.initState();
    if (_isDirectMode) {
      _initDirectChat();
    } else {
      _loadConversations();
      _subscribeRealtime();
    }
  }

  @override
  void dispose() {
    final ch = _channel;
    if (ch != null) {
      _service.unsubscribe(ch);
    }
    _searchCtrl.dispose();
    super.dispose();
  }

  void _subscribeRealtime() {
    final uid = _currentUserId;
    if (uid == null) return;
    try {
      _channel = _service.subscribeToMessages(
        userId: uid,
        onNewMessage: () {
          if (mounted) _loadConversations(silent: true);
        },
      );
    } catch (_) {
      // Temps réel optionnel ; pull-to-refresh reste disponible.
    }
  }

  Future<void> _initDirectChat() async {
    final uid = _currentUserId;
    if (uid == null) {
      setState(() {
        _unauthenticated = true;
        _loading = false;
      });
      return;
    }

    if (widget.idDemande != null) {
      setState(() {
        _resolvedDemandeId = widget.idDemande;
        _loading = false;
      });
      return;
    }

    setState(() => _resolvingDirect = true);
    try {
      final found = await _service.findDemandeIdForArtisan(
        clientId: uid,
        artisanId: widget.idArtisan!,
      );
      if (!mounted) return;
      setState(() {
        _resolvedDemandeId = found;
        _resolvingDirect = false;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _resolvingDirect = false;
        _loading = false;
      });
    }
  }

  Future<void> _loadConversations({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
        _unauthenticated = false;
      });
    }

    final uid = _currentUserId;
    if (uid == null) {
      if (!mounted) return;
      setState(() {
        _unauthenticated = true;
        _loading = false;
      });
      return;
    }

    try {
      final list = await _service.getConversations(uid);
      if (!mounted) return;
      setState(() {
        _conversations = list;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _openConversation(ClientConversation c) async {
    final uid = _currentUserId;
    if (uid == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChatDetailPage(
          currentUserId: uid,
          demandeId: c.demandeId,
          idArtisan: c.artisanId,
          nomArtisan: c.nomArtisan,
          metierArtisan: c.metierArtisan,
          photoArtisan: c.photoArtisan,
          enLigne: c.enLigne,
          demandeDescription: c.demandeDescription,
          messageService: _service,
        ),
      ),
    );
    if (mounted) _loadConversations(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_isDirectMode) {
      final uid = _currentUserId;
      if (_unauthenticated || uid == null) {
        return _buildScaffoldMessage(
          title: 'Messages',
          icon: Icons.lock_outline_rounded,
          heading: 'Connexion requise',
          body: 'Veuillez vous connecter pour accéder à la messagerie.',
          actionLabel: 'Se connecter',
          onAction: () => Navigator.of(context).pushNamed(AppRoutes.login),
        );
      }
      if (_resolvingDirect || _loading) {
        return Scaffold(
          backgroundColor: AppTheme.lightSurface,
          appBar: AppBar(
            title: Text(widget.nomArtisan ?? 'Discussion'),
          ),
          body: const Center(
            child: CircularProgressIndicator(color: AppTheme.primaryOrange),
          ),
        );
      }
      if (_error != null) {
        return _buildScaffoldMessage(
          title: widget.nomArtisan ?? 'Discussion',
          icon: Icons.error_outline_rounded,
          iconColor: AppTheme.errorColor,
          heading: 'Chargement impossible',
          body: _error!,
          actionLabel: 'Réessayer',
          onAction: _initDirectChat,
        );
      }
      if (_resolvedDemandeId == null) {
        return _buildScaffoldMessage(
          title: widget.nomArtisan ?? 'Discussion',
          icon: Icons.chat_bubble_outline_rounded,
          heading: 'Aucune demande liée',
          body:
              'Envoyez d\'abord une demande de service à cet artisan pour démarrer une conversation.',
        );
      }
      return ChatDetailPage(
        currentUserId: uid,
        demandeId: _resolvedDemandeId!,
        idArtisan: widget.idArtisan ?? '',
        nomArtisan: widget.nomArtisan ?? 'Artisan',
        metierArtisan: widget.metierArtisan ?? '',
        photoArtisan: widget.photoArtisan,
        messageService: _service,
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.lightSurface,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.navyBlue,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FixItLogo.appBar(
              widthFactor: 0.12,
              minWidth: 28,
              maxWidth: 40,
              maxHeight: 28,
            ),
            SizedBox(width: 8),
            Text(
              'Messages',
              style: TextStyle(
                color: AppTheme.navyBlue,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.lightGrayBorder),
        ),
      ),
      body: _buildConversationsBody(),
    );
  }

  Widget _buildScaffoldMessage({
    required String title,
    required IconData icon,
    required String heading,
    required String body,
    Color iconColor = AppTheme.mutedText,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Scaffold(
      backgroundColor: AppTheme.lightSurface,
      appBar: AppBar(title: Text(title)),
      body: _EmptyMessageState(
        icon: icon,
        iconColor: iconColor,
        title: heading,
        subtitle: body,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
  }

  Widget _buildConversationsBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryOrange),
      );
    }

    if (_unauthenticated) {
      return _EmptyMessageState(
        icon: Icons.lock_outline_rounded,
        title: 'Connexion requise',
        subtitle: 'Connectez-vous pour discuter avec vos artisans.',
        actionLabel: 'Se connecter',
        onAction: () => Navigator.of(context).pushNamed(AppRoutes.login),
      );
    }

    if (_error != null) {
      return _EmptyMessageState(
        icon: Icons.error_outline_rounded,
        iconColor: AppTheme.errorColor,
        title: 'Impossible de charger vos messages',
        subtitle: _error!,
        actionLabel: 'Réessayer',
        onAction: _loadConversations,
      );
    }

    final filtered = _conversations.where((c) {
      if (_query.isEmpty) return true;
      return c.nomArtisan.toLowerCase().contains(_query) ||
          c.metierArtisan.toLowerCase().contains(_query) ||
          c.demandeDescription.toLowerCase().contains(_query);
    }).toList();

    return Column(
      children: [
        _buildSearch(),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.primaryOrange,
            onRefresh: _loadConversations,
            child: filtered.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 90),
                      _EmptyMessageState(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: _query.isEmpty
                            ? 'Aucune conversation'
                            : 'Aucun résultat',
                        subtitle: _query.isEmpty
                            ? 'Vos échanges apparaîtront ici dès qu\'une demande est acceptée ou qu\'un message est envoyé.'
                            : 'Aucune conversation ne correspond à "$_query".',
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildConversationCard(filtered[i]),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearch() {
    return Container(
      color: AppTheme.backgroundWhite,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        decoration: InputDecoration(
          hintText: 'Rechercher un artisan ou une demande...',
          prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.mutedText),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                )
              : null,
          filled: true,
          fillColor: AppTheme.lightSurface,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppTheme.lightGrayBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppTheme.lightGrayBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide:
                const BorderSide(color: AppTheme.primaryOrange, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _buildConversationCard(ClientConversation c) {
    final last = c.lastMessage;
    final fromMe = last != null && last.senderId == _currentUserId;
    final preview = last == null
        ? 'Démarrer la discussion'
        : (fromMe ? 'Vous : ${last.contenu}' : last.contenu);

    return Material(
      color: AppTheme.backgroundWhite,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openConversation(c),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.lightGrayBorder),
            boxShadow: [
              BoxShadow(
                color: AppTheme.navyBlue.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              _Avatar(
                nom: c.nomArtisan,
                photo: c.photoArtisan,
                online: c.enLigne,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.nomArtisan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: AppTheme.navyBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _listTime(c.lastActivity),
                          style: const TextStyle(
                            color: AppTheme.mutedText,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    if (c.metierArtisan.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        c.metierArtisan,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.primaryOrange,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (c.demandeDescription.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        c.demandeDescription,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.mutedText,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 5),
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: last == null
                            ? AppTheme.primaryOrange
                            : const Color(0xFF4B5563),
                        fontWeight:
                            last == null ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.mutedText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  VUE 2 : ÉCRAN DE DISCUSSION TEMPS RÉEL (SUPABASE STREAM)
// ════════════════════════════════════════════════════════════════════════════

class ChatDetailPage extends StatefulWidget {
  const ChatDetailPage({
    super.key,
    required this.currentUserId,
    required this.demandeId,
    required this.idArtisan,
    required this.nomArtisan,
    this.metierArtisan = '',
    this.photoArtisan,
    this.enLigne = false,
    this.demandeDescription,
    this.messageService,
  });

  final String currentUserId;
  final int demandeId;
  final String idArtisan;
  final String nomArtisan;
  final String metierArtisan;
  final String? photoArtisan;
  final bool enLigne;
  final String? demandeDescription;
  final MessageService? messageService;

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  late final MessageService _service = widget.messageService ?? MessageService();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();

  late final Stream<List<Message>> _stream;
  int _lastCount = -1;
  bool _sending = false;
  Evaluation? _existingEvaluation;
  bool _loadingEvaluation = true;

  @override
  void initState() {
    super.initState();
    _stream = _service.streamMessages(widget.demandeId);
    _loadExistingEvaluation();
  }

  Future<void> _loadExistingEvaluation() async {
    if (!SupabaseService.isInitialized) {
      if (mounted) setState(() => _loadingEvaluation = false);
      return;
    }
    try {
      final row = await SupabaseService.client
          .from('evaluations')
          .select(
            'id_evaluation, note, commentaire, date_evaluation, client_id, artisan_id, demande_id',
          )
          .eq('demande_id', widget.demandeId)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _existingEvaluation = row == null
            ? null
            : Evaluation.fromJson(Map<String, dynamic>.from(row));
        _loadingEvaluation = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingEvaluation = false);
    }
  }

  Future<void> _openEvaluationSheet() async {
    if (_existingEvaluation != null) return;
    final saved = await showModalBottomSheet<Evaluation>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _ChatEvaluationSheet(
        clientId: widget.currentUserId,
        artisanId: widget.idArtisan,
        nomArtisan: widget.nomArtisan,
        demandeId: widget.demandeId,
      ),
    );
    if (saved != null && mounted) {
      setState(() => _existingEvaluation = saved);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Merci ! Votre évaluation a été enregistrée.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: _kOnline,
          ),
        );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(
          max,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(max);
      }
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.errorColor,
        ),
      );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    _controller.clear();

    try {
      await _service.envoyerMessage(
        demandeId: widget.demandeId,
        senderId: widget.currentUserId,
        contenu: text,
        artisanId: widget.idArtisan,
      );
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        _controller.text = text;
        _snack(e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final desc = widget.demandeDescription?.trim() ?? '';

    return Scaffold(
      backgroundColor: AppTheme.lightSurface,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.navyBlue,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.navyBlue),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Row(
          children: [
            _Avatar(
              nom: widget.nomArtisan,
              photo: widget.photoArtisan,
              radius: 19,
              online: widget.enLigne,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.nomArtisan,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.navyBlue,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  if (widget.metierArtisan.isNotEmpty)
                    Text(
                      widget.metierArtisan,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.primaryOrange,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.lightGrayBorder),
        ),
      ),
      body: Column(
        children: [
          if (desc.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: const BoxDecoration(
                color: AppTheme.lightOrangeSurface,
                border: Border(
                  bottom: BorderSide(color: AppTheme.lightGrayBorder),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.build_circle_outlined,
                    size: 16,
                    color: AppTheme.primaryOrange,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      desc,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.navyBlue,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (!_loadingEvaluation) _buildEvaluationBanner(),
          Expanded(child: _buildMessagesArea()),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildEvaluationBanner() {
    final existing = _existingEvaluation;
    if (existing != null) {
      final noteInt = existing.note.round().clamp(1, 5);
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: const BoxDecoration(
          color: AppTheme.backgroundWhite,
          border: Border(
            bottom: BorderSide(color: AppTheme.lightGrayBorder),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: _kOnline,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Votre évaluation : ',
                        style: TextStyle(
                          color: AppTheme.navyBlue,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      for (var i = 1; i <= 5; i++)
                        Icon(
                          i <= noteInt
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 15,
                          color: AppTheme.primaryOrange,
                        ),
                    ],
                  ),
                  if (existing.commentaire.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      existing.commentaire,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: AppTheme.backgroundWhite,
        border: Border(
          bottom: BorderSide(color: AppTheme.lightGrayBorder),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.star_outline_rounded,
            color: AppTheme.primaryOrange,
            size: 18,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Satisfait de cet artisan ?',
              style: TextStyle(
                color: AppTheme.navyBlue,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: _openEvaluationSheet,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryOrange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 34),
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text("Évaluer l'artisan"),
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesArea() {
    return StreamBuilder<List<Message>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _EmptyMessageState(
            icon: Icons.error_outline_rounded,
            iconColor: AppTheme.errorColor,
            title: 'Erreur de connexion',
            subtitle: snapshot.error.toString().replaceFirst('Exception: ', ''),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primaryOrange),
          );
        }

        final messages = snapshot.data!;
        if (messages.length != _lastCount) {
          final isFirst = _lastCount == -1;
          _lastCount = messages.length;
          _scrollToBottom(animate: !isFirst);
        }

        if (messages.isEmpty) {
          return const _EmptyMessageState(
            icon: Icons.waving_hand_outlined,
            iconColor: AppTheme.primaryOrange,
            title: 'Démarrez la conversation',
            subtitle:
                'Envoyez un premier message pour convenir des détails avec votre artisan.',
          );
        }

        return ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          itemCount: messages.length,
          itemBuilder: (_, i) {
            final msg = messages[i];
            final prev = i > 0 ? messages[i - 1] : null;
            final showDayHeader = prev == null ||
                _dayKey(prev.dateMessage) != _dayKey(msg.dateMessage);

            return Column(
              children: [
                if (showDayHeader) _buildDayPill(msg.dateMessage),
                _buildBubble(msg, msg.senderId == widget.currentUserId),
              ],
            );
          },
        );
      },
    );
  }

  String _dayKey(DateTime d) {
    final l = d.toLocal();
    return '${l.year}-${l.month}-${l.day}';
  }

  Widget _buildDayPill(DateTime date) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.lightGrayBorder),
        ),
        child: Text(
          _dayHeaderLabel(date),
          style: const TextStyle(
            color: AppTheme.mutedText,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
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
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.76,
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color:
                    isMine ? AppTheme.primaryOrange : AppTheme.backgroundWhite,
                borderRadius: radius,
                border: isMine
                    ? null
                    : Border.all(color: AppTheme.lightGrayBorder),
              ),
              child: Text(
                m.contenu,
                style: TextStyle(
                  color: isMine ? Colors.white : AppTheme.navyBlue,
                  fontSize: 14.5,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              _hhmm(m.dateMessage),
              style: const TextStyle(
                color: AppTheme.mutedText,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.backgroundWhite,
        border: Border(top: BorderSide(color: AppTheme.lightGrayBorder)),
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
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'Écrire un message...',
                    hintStyle: const TextStyle(
                      color: AppTheme.mutedText,
                      fontSize: 14,
                    ),
                    filled: true,
                    fillColor: AppTheme.lightSurface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(
                        color: AppTheme.primaryOrange,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 46,
                height: 46,
                child: Material(
                  color: AppTheme.primaryOrange,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _sending ? null : _send,
                    child: Center(
                      child: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyMessageState extends StatelessWidget {
  const _EmptyMessageState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor = AppTheme.mutedText,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: iconColor),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.navyBlue,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.mutedText,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: 190,
                child: ElevatedButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChatEvaluationSheet extends StatefulWidget {
  const _ChatEvaluationSheet({
    required this.clientId,
    required this.artisanId,
    required this.nomArtisan,
    required this.demandeId,
  });

  final String clientId;
  final String artisanId;
  final String nomArtisan;
  final int demandeId;

  @override
  State<_ChatEvaluationSheet> createState() => _ChatEvaluationSheetState();
}

class _ChatEvaluationSheetState extends State<_ChatEvaluationSheet> {
  final _commentCtrl = TextEditingController();
  int _rating = 0;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_rating < 1 || _rating > 5) {
      setState(() => _error = 'Veuillez sélectionner une note entre 1 et 5.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final client = SupabaseService.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null || userId != widget.clientId) {
        throw Exception('Session client invalide. Veuillez vous reconnecter.');
      }

      // Vérifie que le client connecté est bien propriétaire de la demande.
      final demandeRow = await client
          .from('demandes')
          .select('id_demande, client_id, artisan_id')
          .eq('id_demande', widget.demandeId)
          .eq('client_id', userId)
          .eq('artisan_id', widget.artisanId)
          .maybeSingle();
      if (demandeRow == null) {
        throw Exception(
          "Impossible de vérifier cette demande pour l'artisan sélectionné.",
        );
      }

      final existing = await client
          .from('evaluations')
          .select('id_evaluation')
          .eq('demande_id', widget.demandeId)
          .maybeSingle();
      if (existing != null) {
        throw Exception('Vous avez déjà évalué cette intervention.');
      }

      final evaluation = Evaluation(
        note: _rating.toDouble(),
        commentaire: _commentCtrl.text.trim(),
        dateEvaluation: DateTime.now(),
        clientId: userId,
        artisanId: widget.artisanId,
        demandeId: widget.demandeId,
      );

      final inserted = await client
          .from('evaluations')
          .insert(evaluation.toJson())
          .select(
            'id_evaluation, note, commentaire, date_evaluation, client_id, artisan_id, demande_id',
          )
          .single();

      try {
        await client.from('notifications').insert({
          'contenu':
              'Vous avez reçu une nouvelle évaluation (${evaluation.note.toInt()}/5).',
          'lu': false,
          'demande_id': widget.demandeId,
          'artisan_id': widget.artisanId,
        });
      } catch (_) {}

      if (!mounted) return;
      Navigator.pop(
        context,
        Evaluation.fromJson(Map<String, dynamic>.from(inserted)),
      );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.code == '23505'
            ? 'Vous avez déjà évalué cette intervention.'
            : 'Erreur Supabase : ${e.message}';
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Évaluer ${widget.nomArtisan}',
            style: const TextStyle(
              color: AppTheme.navyBlue,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Choisissez une note de 1 à 5 étoiles',
            style: TextStyle(color: AppTheme.mutedText, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed:
                      _submitting ? null : () => setState(() => _rating = i),
                  icon: Icon(
                    i <= _rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: AppTheme.primaryOrange,
                    size: 36,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _commentCtrl,
            enabled: !_submitting,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Écrire un commentaire (facultatif)...',
              filled: true,
              fillColor: AppTheme.lightSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.lightGrayBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.lightGrayBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.primaryOrange),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(
                color: AppTheme.errorColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryOrange,
                foregroundColor: Colors.white,
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Envoyer mon évaluation'),
            ),
          ),
        ],
      ),
    );
  }
}
