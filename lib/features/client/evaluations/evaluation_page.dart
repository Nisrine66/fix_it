import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/evaluation.dart';
import '../../../models/metier.dart';
import '../../../services/supabase_service.dart';

const Color _kStarOff = Color(0xFFD9DCE1);
const Color _kSuccess = Color(0xFF1E8E5A);

/// Page permettant au client d'évaluer un artisan après une intervention,
/// ou de consulter ses interventions clôturées à évaluer et ses avis publiés.
class EvaluationPage extends StatefulWidget {
  const EvaluationPage({
    super.key,
    this.idArtisan,
    this.nomArtisan,
    this.metier,
    this.ville,
    this.photoArtisan,
    this.titreService,
    this.dateIntervention,
    this.montant,
    this.idDemande,
  });

  final String? idArtisan;
  final String? nomArtisan;
  final String? metier;
  final String? ville;
  final String? photoArtisan;
  final String? titreService;
  final String? dateIntervention;
  final num? montant;
  final int? idDemande;

  @override
  State<EvaluationPage> createState() => _EvaluationPageState();
}

class _EvaluationPageState extends State<EvaluationPage> {
  static const int _maxChars = 500;

  static const List<_Tag> _tags = [
    _Tag('Ponctuel', Icons.access_time_rounded),
    _Tag('Travail soigné', Icons.auto_awesome_rounded),
    _Tag('Prix juste', Icons.sell_outlined),
    _Tag('Professionnel', Icons.verified_user_outlined),
    _Tag('Bonne communication', Icons.chat_bubble_outline_rounded),
    _Tag('Propre', Icons.cleaning_services_outlined),
  ];

  final TextEditingController _commentController = TextEditingController();
  final Set<String> _selectedTags = {};

  int _rating = 0;
  bool _loadingInit = true;
  bool _submitting = false;
  bool _unauthenticated = false;
  String? _error;

  // Données chargées en mode formulaire.
  int? _existingEvalId;
  num? _resolvedMontant;
  String? _resolvedNomArtisan;
  String? _resolvedMetier;
  String? _resolvedVille;
  String? _resolvedPhoto;
  String? _resolvedTitre;
  String? _resolvedDate;

  // Données chargées en mode hub (sans idDemande/idArtisan).
  List<_EvaluationItem> _pendingDemandes = const [];
  List<_EvaluationItem> _publishedEvaluations = const [];

  bool get _isFormMode =>
      widget.idArtisan != null &&
      widget.idArtisan!.isNotEmpty &&
      widget.idDemande != null;

  @override
  void initState() {
    super.initState();
    _commentController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadInitial();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loadingInit = true;
      _error = null;
      _unauthenticated = false;
    });

    final client = SupabaseService.isInitialized ? SupabaseService.client : null;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) {
      if (!mounted) return;
      setState(() {
        _unauthenticated = true;
        _loadingInit = false;
      });
      return;
    }

    if (_isFormMode) {
      await _loadFormContext(client, userId);
    } else {
      await _loadHubData(client, userId);
    }
  }

  Future<void> _loadFormContext(SupabaseClient client, String userId) async {
    _resolvedNomArtisan = widget.nomArtisan?.trim();
    _resolvedMetier = widget.metier?.trim();
    _resolvedVille = widget.ville?.trim();
    _resolvedPhoto = widget.photoArtisan?.trim();
    _resolvedTitre = widget.titreService?.trim();
    _resolvedDate = widget.dateIntervention?.trim();
    _resolvedMontant = widget.montant;

    try {
      final results = await Future.wait<dynamic>([
        client
            .from('evaluations')
            .select(
              'id_evaluation, note, commentaire, date_evaluation, client_id, artisan_id, demande_id',
            )
            .eq('demande_id', widget.idDemande!)
            .maybeSingle(),
        if (_resolvedMontant == null || _resolvedMontant == 0)
          _safeAcceptedDevisPrix(client, widget.idDemande!)
        else
          Future<num?>.value(null),
        if (_resolvedNomArtisan == null || _resolvedNomArtisan!.isEmpty)
          client
              .from('utilisateurs')
              .select('id, nom, ville, photo_profil')
              .eq('id', widget.idArtisan!)
              .maybeSingle()
        else
          Future.value(null),
      ]);

      final existingRow = results[0] as Map<String, dynamic>?;
      if (existingRow != null) {
        final existing = Evaluation.fromJson(existingRow);
        _existingEvalId = existing.idEvaluation;
        _rating = existing.note.round().clamp(1, 5);
        _selectedTags
          ..clear()
          ..addAll(existing.pointsPositifs);
        _commentController.text = existing.commentaire;
      }

      final devisPrix = results[1] as num?;
      if (devisPrix != null) {
        _resolvedMontant = devisPrix;
      }

      final userRow = results[2] as Map<String, dynamic>?;
      if (userRow != null) {
        _resolvedNomArtisan = (userRow['nom'] ?? 'Artisan').toString().trim();
        _resolvedVille ??= (userRow['ville'] as String?)?.trim();
        _resolvedPhoto ??= (userRow['photo_profil'] as String?)?.trim();
      }

      if (!mounted) return;
      setState(() => _loadingInit = false);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger les données : ${e.message}';
        _loadingInit = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Erreur inattendue lors du chargement.';
        _loadingInit = false;
      });
    }
  }

  Future<void> _loadHubData(SupabaseClient client, String userId) async {
    try {
      final results = await Future.wait<List<dynamic>>([
        client
            .from('demandes')
            .select(
              'id_demande, date_demande, statut, description, artisan_id, client_id',
            )
            .eq('client_id', userId)
            .eq('statut', 'cloture')
            .order('date_demande', ascending: false),
        client
            .from('evaluations')
            .select(
              'id_evaluation, note, commentaire, date_evaluation, client_id, artisan_id, demande_id',
            )
            .eq('client_id', userId)
            .order('date_evaluation', ascending: false),
      ]);

      final demandes = results[0]
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      final evaluations = results[1]
          .map((r) => Evaluation.fromJson(Map<String, dynamic>.from(r as Map)))
          .toList();

      final artisanIds = <String>{
        for (final d in demandes) d['artisan_id'].toString(),
        for (final e in evaluations) e.artisanId,
      }.where((id) => id.isNotEmpty).toList();

      final demandeIds = <int>{
        for (final d in demandes) _asInt(d['id_demande']),
        for (final e in evaluations) e.demandeId,
      }.toList();

      final metaFutures = await Future.wait<List<dynamic>>([
        if (artisanIds.isNotEmpty)
          client
              .from('utilisateurs')
              .select('id, nom, ville, photo_profil')
              .inFilter('id', artisanIds)
        else
          Future.value(const []),
        if (artisanIds.isNotEmpty)
          client
              .from('artisan_metiers')
              .select('artisan_id, metier_id')
              .inFilter('artisan_id', artisanIds)
        else
          Future.value(const []),
        client.from('metiers').select('id_metier, nom_metier'),
        if (demandeIds.isNotEmpty)
          _safeAcceptedDevisList(client, demandeIds)
        else
          Future.value(const []),
        if (demandeIds.isNotEmpty)
          client
              .from('demandes')
              .select('id_demande, description, date_demande')
              .inFilter('id_demande', demandeIds)
        else
          Future.value(const []),
      ]);

      final userById = <String, Map<String, dynamic>>{};
      for (final row in metaFutures[0]) {
        final m = Map<String, dynamic>.from(row as Map);
        userById[m['id'].toString()] = m;
      }

      final metierById = <int, String>{};
      for (final row in metaFutures[2]) {
        final m = Metier.fromJson(Map<String, dynamic>.from(row as Map));
        if (m.nomMetier.isNotEmpty) metierById[m.idMetier] = m.nomMetier;
      }

      final metiersByArtisan = <String, List<String>>{};
      for (final row in metaFutures[1]) {
        final m = Map<String, dynamic>.from(row as Map);
        final aId = m['artisan_id'].toString();
        final nomMetier = metierById[_asInt(m['metier_id'])];
        if (nomMetier != null) {
          metiersByArtisan.putIfAbsent(aId, () => []).add(nomMetier);
        }
      }

      final prixByDemande = <int, num>{};
      for (final row in metaFutures[3]) {
        final m = Map<String, dynamic>.from(row as Map);
        final dId = _asInt(m['demande_id']);
        if (m['prix'] is num) prixByDemande[dId] = m['prix'] as num;
      }

      final demandeById = <int, Map<String, dynamic>>{};
      for (final row in metaFutures[4]) {
        final m = Map<String, dynamic>.from(row as Map);
        demandeById[_asInt(m['id_demande'])] = m;
      }

      final evaluatedDemandeIds = evaluations.map((e) => e.demandeId).toSet();

      final pending = <_EvaluationItem>[];
      for (final d in demandes) {
        final dId = _asInt(d['id_demande']);
        if (evaluatedDemandeIds.contains(dId)) continue;
        final aId = d['artisan_id'].toString();
        final user = userById[aId];
        final date = DateTime.tryParse(d['date_demande']?.toString() ?? '')
                ?.toLocal() ??
            DateTime.now();
        pending.add(
          _EvaluationItem(
            demandeId: dId,
            artisanId: aId,
            nomArtisan: _formatUserName(user),
            metier: (metiersByArtisan[aId] ?? const []).join(' • '),
            ville: (user?['ville'] ?? '').toString().trim(),
            photoArtisan: (user?['photo_profil'] as String?)?.trim(),
            titreService: (d['description'] ?? 'Intervention').toString().trim(),
            dateLabel: _fmtDate(date),
            montant: prixByDemande[dId],
          ),
        );
      }

      final published = <_EvaluationItem>[];
      for (final ev in evaluations) {
        final user = userById[ev.artisanId];
        final dem = demandeById[ev.demandeId];
        final demDate = DateTime.tryParse(dem?['date_demande']?.toString() ?? '')
                ?.toLocal() ??
            ev.dateEvaluation;
        published.add(
          _EvaluationItem(
            demandeId: ev.demandeId,
            artisanId: ev.artisanId,
            nomArtisan: _formatUserName(user),
            metier: (metiersByArtisan[ev.artisanId] ?? const []).join(' • '),
            ville: (user?['ville'] ?? '').toString().trim(),
            photoArtisan: (user?['photo_profil'] as String?)?.trim(),
            titreService:
                (dem?['description'] ?? 'Intervention').toString().trim(),
            dateLabel: _fmtDate(demDate),
            montant: prixByDemande[ev.demandeId],
            evaluation: ev,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _pendingDemandes = pending;
        _publishedEvaluations = published;
        _loadingInit = false;
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger vos évaluations : ${e.message}';
        _loadingInit = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Erreur inattendue lors du chargement des évaluations.';
        _loadingInit = false;
      });
    }
  }

  Future<num?> _safeAcceptedDevisPrix(
    SupabaseClient client,
    int demandeId,
  ) async {
    try {
      final row = await client
          .from('devis')
          .select('prix')
          .eq('demande_id', demandeId)
          .eq('statut', 'accepte')
          .maybeSingle();
      return row?['prix'] as num?;
    } catch (_) {
      return null;
    }
  }

  Future<List<dynamic>> _safeAcceptedDevisList(
    SupabaseClient client,
    List<int> demandeIds,
  ) async {
    try {
      final rows = await client
          .from('devis')
          .select('demande_id, prix')
          .inFilter('demande_id', demandeIds)
          .eq('statut', 'accepte');
      return rows as List<dynamic>;
    } catch (_) {
      return const [];
    }
  }

  int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.parse(value.toString());
  }

  String _formatUserName(Map<String, dynamic>? user) {
    if (user == null) return 'Artisan';
    final prenom = (user['prenom'] ?? '').toString().trim();
    final nom = (user['nom'] ?? '').toString().trim();
    final full = [prenom, nom].where((s) => s.isNotEmpty).join(' ');
    return full.isEmpty ? 'Artisan' : full;
  }

  String _fmtDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  String get _ratingLabel => switch (_rating) {
        1 => 'Très insatisfait',
        2 => 'Insatisfait',
        3 => 'Correct',
        4 => 'Très satisfait !',
        5 => 'Excellent !',
        _ => 'Touchez une étoile pour noter',
      };

  String get _displayArtisan =>
      (_resolvedNomArtisan == null || _resolvedNomArtisan!.isEmpty)
          ? 'Artisan'
          : _resolvedNomArtisan!;

  String get _prenomArtisan => _displayArtisan.split(' ').first;

  String? get _montantFormate {
    final m = _resolvedMontant;
    if (m == null || m <= 0) return null;
    return m == m.roundToDouble()
        ? '${m.toInt()} MAD'
        : '${m.toStringAsFixed(2)} MAD';
  }

  void _showSnack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppTheme.errorColor : _kSuccess,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_rating == 0) {
      _showSnack(
        'Veuillez sélectionner une note avant de publier.',
        error: true,
      );
      return;
    }

    final client = SupabaseService.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      _showSnack(
        'Vous devez être connecté pour publier un avis.',
        error: true,
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      final evaluation = Evaluation(
        idEvaluation: _existingEvalId,
        note: _rating.toDouble(),
        commentaire: _commentController.text.trim(),
        dateEvaluation: DateTime.now(),
        clientId: userId,
        artisanId: widget.idArtisan!,
        demandeId: widget.idDemande!,
        pointsPositifs: _selectedTags.toList(),
      );

      if (_existingEvalId != null) {
        await client
            .from('evaluations')
            .update({
              'note': evaluation.note,
              'commentaire': evaluation.toJson()['commentaire'],
              'date_evaluation': evaluation.dateEvaluation.toUtc().toIso8601String(),
            })
            .eq('id_evaluation', _existingEvalId!)
            .eq('client_id', userId);
      } else {
        await client.from('evaluations').insert(evaluation.toJson());
        await _notifyArtisan(client, evaluation);
      }

      if (!mounted) return;
      _showSnack(
        _existingEvalId != null
            ? 'Votre avis a été mis à jour.'
            : 'Merci ! Votre avis a été publié.',
      );
      Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      _showSnack('Erreur Supabase : ${e.message}', error: true);
    } catch (_) {
      if (!mounted) return;
      _showSnack('Une erreur est survenue. Veuillez réessayer.', error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _notifyArtisan(
    SupabaseClient client,
    Evaluation evaluation,
  ) async {
    try {
      await client.from('notifications').insert({
        'contenu':
            'Vous avez reçu une nouvelle évaluation (${evaluation.note.toInt()}/5).',
        'lu': false,
        'demande_id': evaluation.demandeId,
        'artisan_id': evaluation.artisanId,
      });
    } catch (_) {
      // Non bloquant.
    }
  }

  Future<void> _openFormForItem(_EvaluationItem item) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => EvaluationPage(
          idArtisan: item.artisanId,
          nomArtisan: item.nomArtisan,
          metier: item.metier,
          ville: item.ville,
          photoArtisan: item.photoArtisan,
          titreService: item.titreService,
          dateIntervention: item.dateLabel,
          montant: item.montant,
          idDemande: item.demandeId,
        ),
      ),
    );
    if (changed == true && mounted) {
      _loadInitial();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isFormMode
        ? (_existingEvalId != null
            ? 'Modifier mon avis'
            : 'Évaluer le service')
        : 'Mes évaluations';

    return Scaffold(
      backgroundColor: AppTheme.lightSurface,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.navyBlue,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          title,
          style: const TextStyle(
            color: AppTheme.navyBlue,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.lightGrayBorder),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loadingInit) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryOrange),
      );
    }

    if (_unauthenticated) {
      return _EvalStateView(
        icon: Icons.lock_outline_rounded,
        title: 'Connexion requise',
        subtitle: 'Connectez-vous pour consulter ou publier vos évaluations.',
        actionLabel: 'Se connecter',
        onAction: () => Navigator.of(context).pushNamed(AppRoutes.login),
      );
    }

    if (_error != null) {
      return _EvalStateView(
        icon: Icons.error_outline_rounded,
        iconColor: AppTheme.errorColor,
        title: 'Chargement impossible',
        subtitle: _error!,
        actionLabel: 'Réessayer',
        onAction: _loadInitial,
      );
    }

    if (_isFormMode) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _buildSummaryCard(),
              const SizedBox(height: 14),
              _buildRatingCard(),
              const SizedBox(height: 14),
              _buildTagsCard(),
              const SizedBox(height: 14),
              _buildCommentCard(),
              const SizedBox(height: 22),
              _buildActionZone(),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppTheme.primaryOrange,
      onRefresh: _loadInitial,
      child: (_pendingDemandes.isEmpty && _publishedEvaluations.isEmpty)
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 90),
                _EvalStateView(
                  icon: Icons.star_outline_rounded,
                  title: 'Aucune évaluation pour le moment',
                  subtitle:
                      'Une fois qu\'une intervention est clôturée, vous pourrez noter l\'artisan ici.',
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (_pendingDemandes.isNotEmpty) ...[
                  const _SectionHeading(
                    title: 'Interventions à évaluer',
                    icon: Icons.rate_review_outlined,
                  ),
                  const SizedBox(height: 10),
                  for (final item in _pendingDemandes) ...[
                    _PendingEvalCard(
                      item: item,
                      onEvaluate: () => _openFormForItem(item),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 10),
                ],
                if (_publishedEvaluations.isNotEmpty) ...[
                  const _SectionHeading(
                    title: 'Mes avis publiés',
                    icon: Icons.star_rounded,
                  ),
                  const SizedBox(height: 10),
                  for (final item in _publishedEvaluations) ...[
                    _PublishedEvalCard(
                      item: item,
                      onEdit: () => _openFormForItem(item),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ],
            ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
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
      child: child,
    );
  }

  Widget _buildSummaryCard() {
    final hasPhoto = _resolvedPhoto != null && _resolvedPhoto!.isNotEmpty;
    final subtitleParts = [
      if (_resolvedMetier != null && _resolvedMetier!.isNotEmpty)
        _resolvedMetier!,
      if (_resolvedVille != null && _resolvedVille!.isNotEmpty) _resolvedVille!,
    ];
    final amountText = _montantFormate;
    final serviceTitle = (_resolvedTitre ?? '').isEmpty
        ? 'Intervention'
        : _resolvedTitre!;

    return _card(
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppTheme.lightOrangeSurface,
                    foregroundImage:
                        hasPhoto ? NetworkImage(_resolvedPhoto!) : null,
                    onForegroundImageError: hasPhoto ? (_, _) {} : null,
                    child: Text(
                      _displayArtisan[0].toUpperCase(),
                      style: const TextStyle(
                        color: AppTheme.primaryOrange,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryOrange,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(
                        Icons.check,
                        size: 11,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayArtisan,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navyBlue,
                      ),
                    ),
                    if (subtitleParts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitleParts.join(' • '),
                        style: const TextStyle(
                          color: AppTheme.mutedText,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.lightOrangeSurface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        serviceTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.primaryOrange,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if ((_resolvedDate != null && _resolvedDate!.isNotEmpty) ||
              amountText != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: AppTheme.lightGrayBorder),
            ),
            Row(
              children: [
                if (_resolvedDate != null && _resolvedDate!.isNotEmpty) ...[
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: AppTheme.mutedText,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Intervention du $_resolvedDate',
                      style: const TextStyle(
                        color: AppTheme.mutedText,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                if (amountText != null)
                  Text(
                    amountText,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppTheme.navyBlue,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRatingCard() {
    return _card(
      child: Column(
        children: [
          const Text(
            "Comment évaluez-vous l'intervention ?",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final starValue = index + 1;
              final selected = starValue <= _rating;
              return GestureDetector(
                onTap: () => setState(() => _rating = starValue),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: AnimatedScale(
                    scale: selected ? 1.08 : 1.0,
                    duration: const Duration(milliseconds: 140),
                    child: Icon(
                      Icons.star_rounded,
                      size: 44,
                      color: selected ? AppTheme.primaryOrange : _kStarOff,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          Text(
            _ratingLabel,
            style: TextStyle(
              color: _rating == 0 ? AppTheme.mutedText : AppTheme.primaryOrange,
              fontWeight: FontWeight.w700,
              fontSize: 15.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTagsCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Points positifs (optionnel)',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _tags.map((tag) {
              final selected = _selectedTags.contains(tag.label);
              return GestureDetector(
                onTap: () => setState(() {
                  if (selected) {
                    _selectedTags.remove(tag.label);
                  } else {
                    _selectedTags.add(tag.label);
                  }
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.lightOrangeSurface
                        : AppTheme.backgroundWhite,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: selected
                          ? AppTheme.primaryOrange
                          : AppTheme.lightGrayBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tag.icon,
                        size: 16,
                        color: selected
                            ? AppTheme.primaryOrange
                            : AppTheme.mutedText,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tag.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: selected
                              ? AppTheme.primaryOrange
                              : AppTheme.navyBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Votre commentaire (optionnel)',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _commentController,
            maxLines: 4,
            maxLength: _maxChars,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Partagez votre expérience avec $_prenomArtisan...',
              counterText: '',
              filled: true,
              fillColor: AppTheme.lightSurface,
              contentPadding: const EdgeInsets.all(14),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_commentController.text.length} / $_maxChars caractères',
              style: const TextStyle(color: AppTheme.mutedText, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionZone() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.send_rounded, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        _existingEvalId != null
                            ? 'Mettre à jour mon avis'
                            : 'Publier mon avis',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          "Votre avis sera visible sur le profil de l'artisan",
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.mutedText, fontSize: 12.5),
        ),
      ],
    );
  }
}

class _Tag {
  final String label;
  final IconData icon;
  const _Tag(this.label, this.icon);
}

class _EvaluationItem {
  const _EvaluationItem({
    required this.demandeId,
    required this.artisanId,
    required this.nomArtisan,
    required this.metier,
    required this.ville,
    this.photoArtisan,
    required this.titreService,
    required this.dateLabel,
    this.montant,
    this.evaluation,
  });

  final int demandeId;
  final String artisanId;
  final String nomArtisan;
  final String metier;
  final String ville;
  final String? photoArtisan;
  final String titreService;
  final String dateLabel;
  final num? montant;
  final Evaluation? evaluation;
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 19, color: AppTheme.primaryOrange),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.navyBlue,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _PendingEvalCard extends StatelessWidget {
  const _PendingEvalCard({required this.item, required this.onEvaluate});

  final _EvaluationItem item;
  final VoidCallback onEvaluate;

  @override
  Widget build(BuildContext context) {
    final hasPhoto =
        item.photoArtisan != null && item.photoArtisan!.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.lightGrayBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppTheme.lightOrangeSurface,
                foregroundImage:
                    hasPhoto ? NetworkImage(item.photoArtisan!) : null,
                onForegroundImageError: hasPhoto ? (_, _) {} : null,
                child: Text(
                  item.nomArtisan[0].toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.primaryOrange,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.nomArtisan,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppTheme.navyBlue,
                      ),
                    ),
                    if (item.metier.isNotEmpty)
                      Text(
                        item.metier,
                        style: const TextStyle(
                          color: AppTheme.mutedText,
                          fontSize: 12.5,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                item.dateLabel,
                style: const TextStyle(color: AppTheme.mutedText, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.titreService,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.navyBlue, fontSize: 13.5),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: onEvaluate,
              icon: const Icon(Icons.star_outline_rounded, size: 18),
              label: const Text('Évaluer cette intervention'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PublishedEvalCard extends StatelessWidget {
  const _PublishedEvalCard({required this.item, required this.onEdit});

  final _EvaluationItem item;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final ev = item.evaluation!;
    final hasPhoto =
        item.photoArtisan != null && item.photoArtisan!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.lightGrayBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppTheme.lightOrangeSurface,
                foregroundImage:
                    hasPhoto ? NetworkImage(item.photoArtisan!) : null,
                onForegroundImageError: hasPhoto ? (_, _) {} : null,
                child: Text(
                  item.nomArtisan[0].toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.primaryOrange,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.nomArtisan,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppTheme.navyBlue,
                      ),
                    ),
                    Text(
                      item.titreService,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.mutedText,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onEdit,
                child: const Text('Modifier'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Icon(
                  Icons.star_rounded,
                  size: 18,
                  color: i <= ev.note.round()
                      ? AppTheme.primaryOrange
                      : _kStarOff,
                ),
              const SizedBox(width: 8),
              Text(
                '${ev.note.toStringAsFixed(1)} / 5',
                style: const TextStyle(
                  color: AppTheme.navyBlue,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          if (ev.pointsPositifs.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in ev.pointsPositifs)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.lightOrangeSurface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      tag,
                      style: const TextStyle(
                        color: AppTheme.primaryOrange,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (ev.commentaire.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              ev.commentaire,
              style: const TextStyle(
                color: Color(0xFF374151),
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EvalStateView extends StatelessWidget {
  const _EvalStateView({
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
