import 'package:material_ui/material_ui.dart';

import 'package:fix_it/features/client/client_widgets.dart';
import 'package:fix_it/features/client/recherche/artisan_resume.dart';
import 'package:fix_it/features/client/recherche/artisan_service.dart';
import 'package:fix_it/services/demande_service.dart';

/// Fiche détaillée d'un artisan + envoi d'une demande de réservation.
class DetailsArtisanPage extends StatefulWidget {
  const DetailsArtisanPage({super.key, required this.artisan});
  final ArtisanResume artisan;

  @override
  State<DetailsArtisanPage> createState() => _DetailsArtisanPageState();
}

class _DetailsArtisanPageState extends State<DetailsArtisanPage> {
  final _service = ArtisanService();
  late Future<List<AvisArtisan>> _avis;

  @override
  void initState() {
    super.initState();
    _avis = _service.listerAvis(widget.artisan.id);
  }

  void _rechargerAvis() {
    setState(() {
      _avis = _service.listerAvis(widget.artisan.id);
    });
  }

  Future<void> _ouvrirFormulaire() async {
    final envoyee = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _FormulaireDemande(artisan: widget.artisan),
    );
    if (envoyee == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demande envoyée avec succès.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.artisan;
    final aInfos =
        a.ville != null || a.localisation != null || a.telephone != null;

    return Scaffold(
      backgroundColor: FixitColors.fond,
      appBar: fixitAppBar('Détails de l\u2019artisan'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FixitCard(
            child: Column(
              children: [
                AvatarArtisan(nom: a.nom, photoUrl: a.photoProfil, rayon: 44),
                const SizedBox(height: 12),
                Text(
                  a.nom,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: FixitColors.navy,
                  ),
                ),
                if (a.metiers.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final m in a.metiers) PillMetier(m.nomMetier),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Etoiles(a.noteMoyenne ?? 0),
                    const SizedBox(width: 6),
                    Text(
                      a.estNouveau
                          ? 'Nouveau'
                          : '${a.noteAffichee} (${a.nombreAvis} avis)',
                      style: const TextStyle(
                        color: FixitColors.navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StatutBadge(
                  statut: a.disponibilite ? 'en_cours' : 'refusee',
                  libelle: a.disponibilite ? 'Disponible' : 'Indisponible',
                ),
              ],
            ),
          ),
          FixitCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitre('Informations'),
                if (a.ville != null)
                  InfoLigne(
                    icone: Icons.location_city,
                    texte: 'Ville : ${a.ville}',
                  ),
                if (a.localisation != null)
                  InfoLigne(
                    icone: Icons.place_outlined,
                    texte: 'Localisation : ${a.localisation}',
                  ),
                if (a.telephone != null)
                  InfoLigne(
                    icone: Icons.phone_outlined,
                    texte: 'Téléphone : ${a.telephone}',
                  ),
                if (!aInfos)
                  const Text(
                    'Aucune coordonnée renseignée.',
                    style: TextStyle(color: FixitColors.gris, fontSize: 13.5),
                  ),
              ],
            ),
          ),
          FixitCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitre('À propos'),
                Text(
                  a.description ?? 'Aucune description renseignée.',
                  style: TextStyle(
                    color: a.description == null
                        ? FixitColors.gris
                        : FixitColors.navy,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const SectionTitre('Évaluations'),
          FutureBuilder<List<AvisArtisan>>(
            future: _avis,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: FixitColors.orange,
                    ),
                  ),
                );
              }
              if (snap.hasError) {
                return FixitCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          messageErreur(snap.error!),
                          style: const TextStyle(color: FixitColors.rouge),
                        ),
                      ),
                      TextButton(
                        onPressed: _rechargerAvis,
                        child: const Text(
                          'Réessayer',
                          style: TextStyle(color: FixitColors.orange),
                        ),
                      ),
                    ],
                  ),
                );
              }
              final avis = snap.data ?? const [];
              if (avis.isEmpty) {
                return const FixitCard(
                  child: Text(
                    'Aucune évaluation pour le moment.',
                    style: TextStyle(color: FixitColors.gris),
                  ),
                );
              }
              return Column(
                children: [for (final v in avis) _CarteAvis(avis: v)],
              );
            },
          ),
          const SizedBox(height: 8),
          FixitButton(
            label: 'ENVOYER UNE DEMANDE',
            onPressed: _ouvrirFormulaire,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _CarteAvis extends StatelessWidget {
  const _CarteAvis({required this.avis});
  final AvisArtisan avis;

  @override
  Widget build(BuildContext context) {
    return FixitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  avis.nomClient,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: FixitColors.navy,
                  ),
                ),
              ),
              Text(
                formatDate(avis.dateEvaluation),
                style: const TextStyle(color: FixitColors.gris, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Etoiles(avis.note),
          if (avis.commentaire != null) ...[
            const SizedBox(height: 6),
            Text(
              avis.commentaire!,
              style: const TextStyle(color: FixitColors.navy, fontSize: 13.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _FormulaireDemande extends StatefulWidget {
  const _FormulaireDemande({required this.artisan});
  final ArtisanResume artisan;

  @override
  State<_FormulaireDemande> createState() => _FormulaireDemandeState();
}

class _FormulaireDemandeState extends State<_FormulaireDemande> {
  final _controller = TextEditingController();
  final _service = DemandeService();
  DateTime? _dateIntervention;
  bool _envoi = false;
  String? _erreur;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _choisirDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateIntervention ?? today,
      firstDate: today,
      lastDate: DateTime(now.year + 2, 12, 31),
      helpText: "Date d'intervention souhaitée",
    );
    if (picked != null && mounted) {
      setState(() {
        _dateIntervention = picked;
        _erreur = null;
      });
    }
  }

  Future<void> _envoyer() async {
    if (_dateIntervention == null) {
      setState(() => _erreur = "Veuillez choisir une date d'intervention.");
      return;
    }
    if (_controller.text.trim().isEmpty) {
      setState(() => _erreur = 'Décrivez votre besoin avant d\u2019envoyer.');
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await _service.creerDemande(
        artisanId: widget.artisan.id,
        description: _controller.text,
        dateIntervention: _dateIntervention!,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = messageErreur(e);
        _envoi = false;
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Demande pour ${widget.artisan.nom}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: FixitColors.navy,
            ),
          ),
          if (!widget.artisan.disponibilite) ...[
            const SizedBox(height: 8),
            const Text(
              'Note : cet artisan est indiqué comme indisponible.',
              style: TextStyle(color: FixitColors.jaune, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 12),
          InkWell(
            onTap: _envoi ? null : _choisirDate,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: FixitColors.fond,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _dateIntervention == null && _erreur != null
                      ? FixitColors.rouge
                      : FixitColors.bordure,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 18,
                    color: FixitColors.orange,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _dateIntervention == null
                          ? "Choisir la date d'intervention *"
                          : "Intervention le ${formatDate(_dateIntervention!)}",
                      style: TextStyle(
                        color: _dateIntervention == null
                            ? FixitColors.gris
                            : FixitColors.navy,
                        fontWeight: _dateIntervention == null
                            ? FontWeight.w500
                            : FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: FixitColors.gris,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Décrivez votre besoin...',
              filled: true,
              fillColor: FixitColors.fond,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: FixitColors.bordure),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: FixitColors.orange),
              ),
            ),
          ),
          if (_erreur != null) ...[
            const SizedBox(height: 8),
            Text(_erreur!, style: const TextStyle(color: FixitColors.rouge)),
          ],
          const SizedBox(height: 14),
          FixitButton(
            label: 'ENVOYER UNE DEMANDE',
            loading: _envoi,
            onPressed: _envoyer,
          ),
        ],
      ),
    );
  }
}
