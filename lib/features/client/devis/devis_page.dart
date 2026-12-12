import 'package:material_ui/material_ui.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/devis.dart';
import '../../../services/devis_service.dart';
import '../../../services/supabase_service.dart';
import '../messages/messages_page.dart';

const Color _kSuccess = Color(0xFF1E8E5A);
const Color _kSuccessSurface = Color(0xFFE8F6EF);
const Color _kErrorSurface = Color(0xFFFDECEC);

enum _DevisFiltre {
  tous('Tous', null),
  enAttente('En attente', StatutDevis.enAttente),
  acceptes('Acceptés', StatutDevis.accepte),
  refuses('Refusés', StatutDevis.refuse);

  final String label;
  final StatutDevis? statut;
  const _DevisFiltre(this.label, this.statut);
}

/// Page "Mes Devis" de l'espace client, connectée à Supabase (`public.devis`).
class DevisPage extends StatefulWidget {
  const DevisPage({super.key, this.devisService});

  final DevisService? devisService;

  @override
  State<DevisPage> createState() => _DevisPageState();
}

class _DevisPageState extends State<DevisPage> {
  late final DevisService _service = widget.devisService ?? DevisService();

  List<Devis> _devis = const [];
  _DevisFiltre _filtre = _DevisFiltre.tous;
  bool _loading = true;
  bool _unauthenticated = false;
  String? _error;
  int? _updatingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _unauthenticated = false;
    });

    final userId = SupabaseService.isInitialized
        ? SupabaseService.client.auth.currentUser?.id
        : null;

    if (userId == null) {
      if (!mounted) return;
      setState(() {
        _unauthenticated = true;
        _loading = false;
      });
      return;
    }

    try {
      final result = await _service.getDevisByClient(userId);
      if (!mounted) return;
      setState(() {
        _devis = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  List<Devis> get _filtered => _filtre.statut == null
      ? _devis
      : _devis.where((d) => d.statut == _filtre.statut).toList();

  int _countFor(StatutDevis? statut) {
    if (statut == null) return _devis.length;
    return _devis.where((d) => d.statut == statut).length;
  }

  double get _totalAccepte => _devis
      .where((d) => d.statut == StatutDevis.accepte)
      .fold<double>(0, (sum, d) => sum + d.prix);

  Future<void> _changerStatut(Devis devis, StatutDevis nouveau) async {
    if (devis.idDevis == null || _updatingId != null) return;
    final accepter = nouveau == StatutDevis.accepte;

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          accepter ? 'Accepter ce devis ?' : 'Refuser ce devis ?',
          style: const TextStyle(
            color: AppTheme.navyBlue,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          accepter
              ? 'Vous confirmez l\'acceptation du devis "${devis.titre}" pour un montant de ${_fmtMontant(devis.prix)}.'
              : 'Vous êtes sur le point de refuser le devis "${devis.titre}". Cette action est définitive.',
          style: const TextStyle(color: AppTheme.navyBlue, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Annuler',
              style: TextStyle(color: AppTheme.mutedText),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 42),
              backgroundColor:
                  accepter ? AppTheme.primaryOrange : AppTheme.errorColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(accepter ? 'Accepter' : 'Refuser'),
          ),
        ],
      ),
    );
    if (confirme != true) return;

    setState(() => _updatingId = devis.idDevis);
    try {
      if (accepter) {
        await _service.accepterDevis(devis);
      } else {
        await _service.refuserDevis(devis);
      }
      if (!mounted) return;
      setState(() {
        _devis = [
          for (final item in _devis)
            if (item.idDevis == devis.idDevis)
              item.copyWith(statut: nouveau)
            else
              item,
        ];
      });
      _snack(
        accepter
            ? 'Devis accepté avec succès.'
            : 'Devis refusé.',
      );
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _updatingId = null);
    }
  }

  void _openChat(Devis devis) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MessagesPage(
          idArtisan: devis.artisanId,
          nomArtisan: devis.nomArtisan,
          metierArtisan: devis.metierArtisan,
          photoArtisan: devis.photoArtisan,
          idDemande: devis.demandeId,
        ),
      ),
    );
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? AppTheme.errorColor : _kSuccess,
        ),
      );
  }

  static const _mois = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  String _fmtDate(DateTime d) => '${d.day} ${_mois[d.month - 1]} ${d.year}';

  String _fmtMontant(double m) =>
      m == m.roundToDouble() ? '${m.toInt()} MAD' : '${m.toStringAsFixed(2)} MAD';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightSurface,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.navyBlue,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Text(
          'Mes Devis',
          style: TextStyle(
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
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryOrange),
      );
    }

    if (_unauthenticated) {
      return _StateView(
        icon: Icons.lock_outline_rounded,
        title: 'Connexion requise',
        subtitle: 'Connectez-vous pour consulter et gérer vos devis.',
        actionLabel: 'Se connecter',
        onAction: () => Navigator.of(context).pushNamed(AppRoutes.login),
      );
    }

    if (_error != null) {
      return _StateView(
        icon: Icons.error_outline_rounded,
        iconColor: AppTheme.errorColor,
        title: 'Chargement impossible',
        subtitle: _error!,
        actionLabel: 'Réessayer',
        onAction: _load,
      );
    }

    final items = _filtered;

    return Column(
      children: [
        if (_devis.isNotEmpty) _buildSummaryStrip(),
        _buildFilters(),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.primaryOrange,
            onRefresh: _load,
            child: items.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 80),
                      _StateView(
                        icon: Icons.receipt_long_outlined,
                        title: _filtre == _DevisFiltre.tous
                            ? 'Aucun devis reçu'
                            : 'Aucun devis ${_filtre.label.toLowerCase()}',
                        subtitle: _filtre == _DevisFiltre.tous
                            ? 'Les devis envoyés par vos artisans apparaîtront ici.'
                            : 'Essayez un autre filtre pour afficher vos devis.',
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    itemCount: items.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _buildDevisCard(items[i]),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryStrip() {
    final pendingCount = _countFor(StatutDevis.enAttente);
    final acceptedCount = _countFor(StatutDevis.accepte);

    return Container(
      width: double.infinity,
      color: AppTheme.backgroundWhite,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppTheme.navyBlue, Color(0xFF244E78)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            _SummaryMetric(
              label: 'En attente',
              value: '$pendingCount',
              highlight: pendingCount > 0,
            ),
            _summaryDivider(),
            _SummaryMetric(
              label: 'Acceptés',
              value: '$acceptedCount',
            ),
            _summaryDivider(),
            Expanded(
              child: _SummaryMetric(
                label: 'Total accepté',
                value: _fmtMontant(_totalAccepte),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryDivider() => Container(
        width: 1,
        height: 28,
        margin: const EdgeInsets.symmetric(horizontal: 12),
        color: Colors.white24,
      );

  Widget _buildFilters() {
    return Container(
      color: AppTheme.backgroundWhite,
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: _DevisFiltre.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final f = _DevisFiltre.values[i];
          final selected = f == _filtre;
          final count = _countFor(f.statut);

          return GestureDetector(
            onTap: () => setState(() => _filtre = f),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? AppTheme.lightOrangeSurface
                    : AppTheme.backgroundWhite,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? AppTheme.primaryOrange
                      : AppTheme.lightGrayBorder,
                  width: selected ? 1.4 : 1,
                ),
              ),
              child: Text(
                '${f.label} ($count)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppTheme.primaryOrange : AppTheme.navyBlue,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _statusBadge(StatutDevis s) {
    final (Color bg, Color fg) = switch (s) {
      StatutDevis.enAttente => (
          AppTheme.lightOrangeSurface,
          AppTheme.primaryOrange,
        ),
      StatutDevis.accepte => (_kSuccessSurface, _kSuccess),
      StatutDevis.refuse => (_kErrorSurface, AppTheme.errorColor),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        s.label,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildDevisCard(Devis d) {
    final nom = (d.nomArtisan ?? 'Artisan').trim();
    final hasPhoto = d.photoArtisan != null && d.photoArtisan!.isNotEmpty;
    final initiale = nom.isNotEmpty ? nom[0].toUpperCase() : '?';
    final isBusy = _updatingId == d.idDevis;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.lightGrayBorder),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyBlue.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppTheme.lightOrangeSurface,
                foregroundImage: hasPhoto ? NetworkImage(d.photoArtisan!) : null,
                onForegroundImageError: hasPhoto ? (_, _) {} : null,
                child: Text(
                  initiale,
                  style: const TextStyle(
                    color: AppTheme.primaryOrange,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppTheme.navyBlue,
                      ),
                    ),
                    if (d.metierArtisan != null &&
                        d.metierArtisan!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        d.metierArtisan!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.mutedText,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(d.statut),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            d.titre,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: AppTheme.navyBlue,
            ),
          ),
          if (d.demandeDescription != null &&
              d.demandeDescription!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.lightSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.assignment_outlined,
                    size: 14,
                    color: AppTheme.mutedText,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      d.demandeDescription!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.mutedText,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (d.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              d.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => _showDetails(d),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: AppTheme.primaryOrange,
                ),
                icon: const Icon(Icons.visibility_outlined, size: 16),
                label: const Text('Voir détails'),
              ),
              const Spacer(),
              if (d.demandeId != null)
                TextButton.icon(
                  onPressed: () => _openChat(d),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: AppTheme.navyBlue,
                  ),
                  icon: const Icon(Icons.chat_bubble_outline, size: 15),
                  label: const Text('Discuter'),
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: AppTheme.lightGrayBorder),
          ),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 15,
                color: AppTheme.mutedText,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _fmtDate(d.dateCreation),
                  style: const TextStyle(
                    color: AppTheme.mutedText,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                _fmtMontant(d.prix),
                style: const TextStyle(
                  color: AppTheme.primaryOrange,
                  fontWeight: FontWeight.w800,
                  fontSize: 17.5,
                ),
              ),
            ],
          ),
          if (d.statut == StatutDevis.enAttente) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isBusy
                        ? null
                        : () => _changerStatut(d, StatutDevis.refuse),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.errorColor,
                      side: const BorderSide(color: AppTheme.errorColor),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Refuser',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: isBusy
                        ? null
                        : () => _changerStatut(d, StatutDevis.accepte),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryOrange,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isBusy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Accepter',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _showDetails(Devis d) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.45,
        maxChildSize: 0.9,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.lightGrayBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    d.titre,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navyBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _statusBadge(d.statut),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              [
                d.nomArtisan,
                d.metierArtisan,
                d.villeArtisan,
              ].whereType<String>().where((s) => s.isNotEmpty).join(' • '),
              style: const TextStyle(
                color: AppTheme.mutedText,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (d.demandeDescription != null &&
                d.demandeDescription!.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Demande associée',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.navyBlue,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.lightSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.lightGrayBorder),
                ),
                child: Text(
                  d.demandeDescription!,
                  style: const TextStyle(
                    color: AppTheme.navyBlue,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Détail des travaux',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.navyBlue,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              d.description.isEmpty
                  ? 'Aucune description détaillée fournie.'
                  : d.description,
              style: const TextStyle(
                color: Color(0xFF374151),
                fontSize: 14.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            const Divider(color: AppTheme.lightGrayBorder),
            _detailRow('Date de création', _fmtDate(d.dateCreation)),
            _detailRow(
              'Montant total',
              _fmtMontant(d.prix),
              highlight: true,
            ),
            if (d.statut == StatutDevis.enAttente) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _changerStatut(d, StatutDevis.refuse);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorColor,
                        side: const BorderSide(color: AppTheme.errorColor),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Refuser'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _changerStatut(d, StatutDevis.accepte);
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Accepter'),
                    ),
                  ),
                ],
              ),
            ],
            if (d.demandeId != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _openChat(d);
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.navyBlue,
                  side: const BorderSide(color: AppTheme.lightGrayBorder),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Envoyer un message à l\'artisan'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppTheme.mutedText)),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: highlight ? 18 : 14,
              color: highlight ? AppTheme.primaryOrange : AppTheme.navyBlue,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: highlight ? const Color(0xFFFFB28F) : Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _StateView extends StatelessWidget {
  const _StateView({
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
