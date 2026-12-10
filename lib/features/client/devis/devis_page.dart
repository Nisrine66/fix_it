import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../models/devis.dart';
import '../../../services/devis_service.dart';

// ─── Palette ────────────────────────────────────────────────────────────────
const Color _kBackground = Color(0xFFF7F8FA);
const Color _kBorder = Color(0xFFEAECEF);
const Color _kPrimary = Color(0xFFF26522);
const Color _kPrimaryLight = Color(0xFFFFF3EC);
const Color _kTextDark = Color(0xFF1F2933);
const Color _kTextGrey = Color(0xFF6B7280);
const Color _kGreen = Color(0xFF2E7D32);
const Color _kGreenLight = Color(0xFFE8F5E9);
const Color _kRed = Color(0xFFC62828);
const Color _kRedLight = Color(0xFFFFEBEE);

/// Filtres disponibles dans la barre de chips.
enum _Filtre {
  tous('Tous', null),
  enAttente('En attente', StatutDevis.enAttente),
  acceptes('Acceptés', StatutDevis.accepte),
  refuses('Refusés', StatutDevis.refuse);

  final String label;
  final StatutDevis? statut;
  const _Filtre(this.label, this.statut);
}

/// Page "Mes Devis" du client.
class DevisPage extends StatefulWidget {
  /// Si `true`, utilise des données de démonstration (aucun appel Supabase).
  final bool useMockData;

  const DevisPage({super.key, this.useMockData = false});

  @override
  State<DevisPage> createState() => _DevisPageState();
}

class _DevisPageState extends State<DevisPage> {
  final DevisService _service = DevisService();

  List<Devis> _devis = [];
  _Filtre _filtre = _Filtre.tous;
  bool _loading = true;

  /// Devient `true` si on utilise les données de démo (explicitement
  /// ou parce que Supabase n'est pas initialisé).
  bool _mock = false;

  @override
  void initState() {
    super.initState();
    _mock = widget.useMockData;
    _load();
  }

  // ─── Données ──────────────────────────────────────────────────────────────

  /// Vrai si Supabase est initialisé et utilisable.
  bool get _supabaseReady {
    try {
      Supabase.instance.client;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    // Mode démo : explicite ou automatique si Supabase n'est pas prêt.
    if (_mock || !_supabaseReady) {
      _mock = true;
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      setState(() {
        _devis = _mockDevis();
        _loading = false;
      });
      return;
    }

    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception('Vous devez être connecté.');
      final result = await _service.getDevisByClient(userId);
      if (!mounted) return;
      setState(() => _devis = result);
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Devis> get _filtered => _filtre.statut == null
      ? _devis
      : _devis.where((d) => d.statut == _filtre.statut).toList();

  /// Confirme, appelle le service, met à jour la liste puis affiche un SnackBar.
  Future<void> _changerStatut(Devis devis, StatutDevis nouveau) async {
    final accepter = nouveau == StatutDevis.accepte;

    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(accepter ? 'Accepter ce devis ?' : 'Refuser ce devis ?',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          accepter
              ? 'Vous acceptez le devis "${devis.titreService}" de ${_fmtMontant(devis.montant)}.'
              : 'Vous êtes sur le point de refuser le devis "${devis.titreService}".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: _kTextGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(accepter ? 'Accepter' : 'Refuser',
                style: TextStyle(
                    color: accepter ? _kPrimary : _kRed,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirme != true) return;

    try {
      if (!_mock && devis.idDevis != null) {
        accepter
            ? await _service.accepterDevis(devis.idDevis!)
            : await _service.refuserDevis(devis.idDevis!);
      }
      if (!mounted) return;
      // Mise à jour immédiate de la liste locale.
      setState(() {
        final i = _devis.indexWhere((d) => d.idDevis == devis.idDevis);
        if (i != -1) _devis[i] = _devis[i].copyWith(statut: nouveau);
      });
      _snack(accepter ? 'Devis accepté avec succès.' : 'Devis refusé.');
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  void _snack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.red.shade600 : Colors.green.shade600,
      ));
  }

  // ─── Helpers d'affichage ──────────────────────────────────────────────────

  static const _mois = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
    'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'
  ];

  String _fmtDate(DateTime d) => '${d.day} ${_mois[d.month - 1]} ${d.year}';

  String _fmtMontant(double m) =>
      m == m.roundToDouble() ? '${m.toInt()} MAD' : '${m.toStringAsFixed(2)} MAD';

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Text('Mes Devis',
            style: TextStyle(
                color: _kTextDark, fontWeight: FontWeight.bold, fontSize: 18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kBorder),
        ),
      ),
      body: Column(
        children: [
          _buildFilters(),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  /// Barre de chips horizontale.
  Widget _buildFilters() {
    return Container(
      color: Colors.white,
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: _Filtre.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final f = _Filtre.values[i];
          final selected = f == _filtre;
          return GestureDetector(
            onTap: () => setState(() => _filtre = f),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? _kPrimaryLight : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: selected ? _kPrimary : _kBorder),
              ),
              child: Text(f.label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? _kPrimary : _kTextDark,
                  )),
            ),
          );
        },
      ),
    );
  }

  Widget _buildList() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _kPrimary));
    }

    final items = _filtered;

    return RefreshIndicator(
      color: _kPrimary,
      onRefresh: _load,
      child: items.isEmpty
      // ListView scrollable pour que le pull-to-refresh marche même vide.
          ? ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: 320,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.description_outlined,
                    size: 64, color: _kTextGrey),
                SizedBox(height: 12),
                Text('Aucun devis trouvé',
                    style: TextStyle(
                        color: _kTextGrey,
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      )
          : ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _buildDevisCard(items[i]),
        ),
      ),
    );
  }

  /// Badge coloré selon le statut.
  Widget _statusBadge(StatutDevis s) {
    late final Color bg, fg;
    switch (s) {
      case StatutDevis.enAttente:
        bg = _kPrimaryLight;
        fg = _kPrimary;
        break;
      case StatutDevis.accepte:
        bg = _kGreenLight;
        fg = _kGreen;
        break;
      case StatutDevis.refuse:
        bg = _kRedLight;
        fg = _kRed;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
      BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(s.value,
          style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildDevisCard(Devis d) {
    final nom = d.nomArtisan ?? 'Artisan';
    final initiale = nom.isNotEmpty ? nom[0].toUpperCase() : '?';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête : avatar + nom/métier + badge
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _kPrimaryLight,
                child: Text(initiale,
                    style: const TextStyle(
                        color: _kPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nom,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: _kTextDark)),
                    if (d.metierArtisan != null)
                      Text(d.metierArtisan!,
                          style: const TextStyle(color: _kTextGrey, fontSize: 13)),
                  ],
                ),
              ),
              _statusBadge(d.statut),
            ],
          ),
          const SizedBox(height: 14),

          // Corps : titre + description courte + "Voir détails"
          Text(d.titreService,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 16, color: _kTextDark)),
          const SizedBox(height: 6),
          Text(d.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _kTextGrey, fontSize: 14, height: 1.35)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _showDetails(d),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: _kPrimary,
              ),
              child: const Text('Voir détails',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: _kBorder),
          ),

          // Pied : date + montant
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined,
                  size: 16, color: _kTextGrey),
              const SizedBox(width: 6),
              Expanded(
                child: Text(_fmtDate(d.dateCreation),
                    style: const TextStyle(color: _kTextGrey, fontSize: 13.5)),
              ),
              Text(_fmtMontant(d.montant),
                  style: const TextStyle(
                      color: _kPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 17)),
            ],
          ),

          // Boutons d'action : uniquement si "En attente"
          if (d.statut == StatutDevis.enAttente) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _changerStatut(d, StatutDevis.refuse),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kRed,
                      side: const BorderSide(color: _kRed),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Refuser',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _changerStatut(d, StatutDevis.accepte),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kPrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Accepter',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// ModalBottomSheet avec le détail complet du devis.
  void _showDetails(Devis d) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: _kBorder, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(d.titreService,
                      style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: _kTextDark)),
                ),
                _statusBadge(d.statut),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              [d.nomArtisan, d.metierArtisan].whereType<String>().join(' • '),
              style: const TextStyle(color: _kTextGrey, fontSize: 14),
            ),
            const SizedBox(height: 16),
            const Text('Détail des travaux',
                style: TextStyle(fontWeight: FontWeight.bold, color: _kTextDark)),
            const SizedBox(height: 6),
            Text(d.description,
                style: const TextStyle(
                    color: _kTextDark, fontSize: 14.5, height: 1.45)),
            const SizedBox(height: 18),
            const Divider(color: _kBorder),
            _detailRow('Date de création', _fmtDate(d.dateCreation)),
            if (d.dateValidite != null)
              _detailRow('Valable jusqu\'au', _fmtDate(d.dateValidite!)),
            _detailRow('Montant total', _fmtMontant(d.montant), highlight: true),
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
          Text(label, style: const TextStyle(color: _kTextGrey)),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: highlight ? 17 : 14,
                  color: highlight ? _kPrimary : _kTextDark)),
        ],
      ),
    );
  }

  // ─── Données de démonstration ─────────────────────────────────────────────

  List<Devis> _mockDevis() {
    final now = DateTime.now();
    return [
      Devis(
        idDevis: 1,
        idDemande: 10,
        idClient: 'client-demo',
        idArtisan: 'artisan-1',
        nomArtisan: 'Ahmed Bennani',
        metierArtisan: 'Plombier',
        titreService: "Réparation fuite d'eau",
        description:
        "Remplacement du joint et du flexible sous l'évier, vérification de la pression, "
            "test d'étanchéité et nettoyage du chantier. Matériaux inclus (flexible inox, joints, téflon).",
        montant: 450,
        dateCreation: now.subtract(const Duration(days: 1)),
        dateValidite: now.add(const Duration(days: 14)),
      ),
      Devis(
        idDevis: 2,
        idDemande: 11,
        idClient: 'client-demo',
        idArtisan: 'artisan-2',
        nomArtisan: 'Youssef El Amrani',
        metierArtisan: 'Électricien',
        titreService: 'Installation de prises et disjoncteur',
        description:
        'Installation de 4 prises murales et remplacement du disjoncteur principal. '
            'Main-d\'œuvre et câblage inclus.',
        montant: 780,
        dateCreation: now.subtract(const Duration(days: 4)),
        dateValidite: now.add(const Duration(days: 10)),
        statut: StatutDevis.accepte,
      ),
      Devis(
        idDevis: 3,
        idDemande: 12,
        idClient: 'client-demo',
        idArtisan: 'artisan-3',
        nomArtisan: 'Karim Alaoui',
        metierArtisan: 'Peintre',
        titreService: 'Peinture salon et couloir',
        description:
        'Préparation des murs, enduit, deux couches de peinture acrylique. '
            'Surface estimée : 45 m².',
        montant: 1500,
        dateCreation: now.subtract(const Duration(days: 8)),
        statut: StatutDevis.refuse,
      ),
    ];
  }
}