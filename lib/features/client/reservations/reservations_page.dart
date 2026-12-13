import 'package:material_ui/material_ui.dart';

import 'package:fix_it/features/client/client_actions.dart';
import 'package:fix_it/features/client/client_widgets.dart';
import 'package:fix_it/models/reservation.dart';
import 'package:fix_it/services/demande_service.dart';
import 'package:fix_it/services/reservation_service.dart';

/// Liste unique des demandes du client (maquette `client_RESERVATIONS.png`).
///
/// [onOuvrirChat] et [onEvaluer] sont fournis de l'extérieur afin de brancher
/// les écrans de la Personne 3 sans modifier ses fichiers.
class ReservationsPage extends StatefulWidget {
  const ReservationsPage({
    super.key,
    this.titre = 'Mes réservations',
    this.statuts,
    this.onOuvrirChat,
    this.onEvaluer,
  });

  final String titre;
  final List<String>? statuts;
  final void Function(Reservation reservation)? onOuvrirChat;
  final void Function(Reservation reservation)? onEvaluer;

  @override
  State<ReservationsPage> createState() => _ReservationsPageState();
}

class _ReservationsPageState extends State<ReservationsPage> {
  final _reservations = ReservationService();
  final _demandes = DemandeService();

  List<Reservation> _liste = const [];
  bool _chargement = true;
  String? _erreur;
  int? _annulationEnCours;

  String _norm(Object s) =>
      s.toString().split('.').last.replaceAll('_', '').toLowerCase();

  List<Reservation> get _visibles {
    final filtre = widget.statuts ?? const ['en_cours', 'cloture'];
    if (filtre == null) return _liste;
    final voulus = filtre.map(_norm).toSet();
    return _liste
        .where((r) => voulus.contains(_norm(r.demande.statut)))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      final liste = await _reservations.listerMesReservations();
      if (!mounted) return;
      setState(() {
        _liste = liste;
        _chargement = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = messageErreur(e);
        _chargement = false;
      });
    }
  }

  Future<void> _annuler(Reservation r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler la demande ?'),
        content: Text('Votre demande à ${r.nomArtisan} sera supprimée.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Non'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Oui, annuler',
              style: TextStyle(color: FixitColors.rouge),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _annulationEnCours = r.demande.idDemande);
    try {
      await _demandes.annulerDemande(r.demande.idDemande);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demande annulée.')),
      );
      await _charger();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(messageErreur(e))));
    } finally {
      if (mounted) setState(() => _annulationEnCours = null);
    }
  }

  

  void _ouvrirChat(Reservation r) {
    final callback = widget.onOuvrirChat;
    if (callback != null) {
      callback(r);
    } else {
      ouvrirChat(context, r);
    }
  }

  void _evaluer(Reservation r) {
    final callback = widget.onEvaluer;
    if (callback != null) {
      callback(r);
    } else {
      evaluer(context, r);
    }
  }

  void _ouvrirDetails(Reservation r) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _DetailsDemandeSheet(
        reservation: r,
        onAnnuler: () {
          Navigator.pop(ctx);
          _annuler(r);
        },
        onOuvrirChat: () {
          Navigator.pop(ctx);
          _ouvrirChat(r);
        },
        onEvaluer: () {
          Navigator.pop(ctx);
          _evaluer(r);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FixitColors.fond,
      body: SafeArea(
        child: _chargement
            ? const Center(
                child: CircularProgressIndicator(color: FixitColors.orange),
              )
            : _erreur != null
            ? ErreurVue(message: _erreur!, onRetry: _charger)
            : RefreshIndicator(
                color: FixitColors.orange,
                onRefresh: _charger,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    FixitHeader(titre: widget.titre),
                    if (_visibles.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 100),
                        child: VideVue(
                          icone: Icons.event_busy,
                          message: 'Vous n\u2019avez encore aucune demande.',
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            for (final r in _visibles)
                              _CarteReservation(
                                reservation: r,
                                annulationEnCours:
                                    _annulationEnCours == r.demande.idDemande,
                                onTap: () => _ouvrirDetails(r),
                                onAnnuler: () => _annuler(r),
                                onOuvrirChat: () => _ouvrirChat(r),
                                onEvaluer: () => _evaluer(r),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _CarteReservation extends StatelessWidget {
  const _CarteReservation({
    required this.reservation,
    required this.annulationEnCours,
    required this.onTap,
    required this.onAnnuler,
    required this.onOuvrirChat,
    required this.onEvaluer,
  });

  final Reservation reservation;
  final bool annulationEnCours;
  final VoidCallback onTap;
  final VoidCallback onAnnuler;
  final VoidCallback onOuvrirChat;
  final VoidCallback onEvaluer;

  @override
  Widget build(BuildContext context) {
    final d = reservation.demande;
    return FixitCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarArtisan(
                nom: reservation.nomArtisan,
                photoUrl: reservation.photoProfil,
                rayon: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reservation.nomArtisan,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: FixitColors.navy,
                      ),
                    ),
                    if (reservation.nomsMetiers.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final m in reservation.nomsMetiers)
                              PillMetier(m),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatutBadge(statut: d.statut, libelle: d.libelleStatut),
            ],
          ),
          const Divider(height: 22, color: FixitColors.bordure),
          InfoLigne(
            icone: Icons.access_time,
            texte: formatDateHeure(d.dateDemande),
          ),
          if (d.description.isNotEmpty)
            InfoLigne(icone: Icons.description_outlined, texte: d.description),
          if (d.peutOuvrirChat) ...[
            const SizedBox(height: 12),
            FixitButton(
              label: 'Ouvrir le chat',
              icone: Icons.chat_bubble_outline,
              onPressed: onOuvrirChat,
            ),
          ],
          if (d.peutEvaluer) ...[
            const SizedBox(height: 12),
            FixitButton(
              label: 'Évaluer',
              icone: Icons.star_outline_rounded,
              onPressed: onEvaluer,
            ),
          ],
          if (d.peutAnnuler) ...[
            const SizedBox(height: 12),
            FixitButton(
              label: 'Annuler la demande',
              icone: Icons.close,
              outlined: true,
              couleur: FixitColors.rouge,
              loading: annulationEnCours,
              onPressed: onAnnuler,
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailsDemandeSheet extends StatelessWidget {
  const _DetailsDemandeSheet({
    required this.reservation,
    required this.onAnnuler,
    required this.onOuvrirChat,
    required this.onEvaluer,
  });

  final Reservation reservation;
  final VoidCallback onAnnuler;
  final VoidCallback onOuvrirChat;
  final VoidCallback onEvaluer;

  @override
  Widget build(BuildContext context) {
    final d = reservation.demande;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: FixitColors.bordure,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Demande #${d.idDemande}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: FixitColors.navy,
                    ),
                  ),
                ),
                StatutBadge(statut: d.statut, libelle: d.libelleStatut),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                AvatarArtisan(
                  nom: reservation.nomArtisan,
                  photoUrl: reservation.photoProfil,
                  rayon: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reservation.nomArtisan,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: FixitColors.navy,
                        ),
                      ),
                      if (reservation.nomsMetiers.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final m in reservation.nomsMetiers)
                              PillMetier(m),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24, color: FixitColors.bordure),
            InfoLigne(
              icone: Icons.access_time,
              texte: 'Date : ${formatDateHeure(d.dateDemande)}',
            ),
            if (reservation.villeArtisan != null)
              InfoLigne(
                icone: Icons.location_on_outlined,
                texte: 'Ville : ${reservation.villeArtisan}',
              ),
            if (reservation.telephoneArtisan != null)
              InfoLigne(
                icone: Icons.phone_outlined,
                texte: 'Téléphone : ${reservation.telephoneArtisan}',
              ),
            const SizedBox(height: 10),
            const SectionTitre('Description'),
            Text(
              d.description.isEmpty
                  ? 'Aucune description fournie.'
                  : d.description,
              style: const TextStyle(color: FixitColors.navy, fontSize: 14),
            ),
            if (d.peutOuvrirChat) ...[
              const SizedBox(height: 18),
              FixitButton(
                label: 'Ouvrir le chat',
                icone: Icons.chat_bubble_outline,
                onPressed: onOuvrirChat,
              ),
            ],
            if (d.peutEvaluer) ...[
              const SizedBox(height: 18),
              FixitButton(
                label: 'Évaluer',
                icone: Icons.star_outline_rounded,
                onPressed: onEvaluer,
              ),
            ],
            if (d.peutAnnuler) ...[
              const SizedBox(height: 18),
              FixitButton(
                label: 'Annuler la demande',
                icone: Icons.close,
                outlined: true,
                couleur: FixitColors.rouge,
                onPressed: onAnnuler,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
