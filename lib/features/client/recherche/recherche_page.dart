import 'package:material_ui/material_ui.dart';

import 'package:fix_it/core/theme/app_theme.dart';
import 'package:fix_it/features/client/client_widgets.dart';
import 'package:fix_it/features/client/recherche/artisan_resume.dart';
import 'package:fix_it/features/client/recherche/artisan_service.dart';
import 'package:fix_it/features/client/recherche/details_artisan_page.dart';
import 'package:fix_it/models/metier.dart';
import 'package:fix_it/shared/widgets/fix_it_logo.dart';

/// Écran principal de recherche d'artisans (maquette `client_RECHERCHE.png`).
class RecherchePage extends StatefulWidget {
  const RecherchePage({super.key});

  @override
  State<RecherchePage> createState() => _RecherchePageState();
}

class _RecherchePageState extends State<RecherchePage> {
  final _service = ArtisanService();
  final _champ = TextEditingController();

  List<ArtisanResume> _tous = const [];
  List<Metier> _metiers = const [];
  bool _chargement = true;
  String? _erreur;
  int? _idMetier;
  String? _ville;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      final resultats = await Future.wait([
        _service.listerTous(),
        _service.listerMetiers(),
      ]);
      if (!mounted) return;
      setState(() {
        _tous = resultats[0] as List<ArtisanResume>;
        _metiers = resultats[1] as List<Metier>;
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

  void _reinitialiserFiltres() {
    _champ.clear();
    setState(() {
      _idMetier = null;
      _ville = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final villes = _service.villesDe(_tous);
    final idMetierValide = _metiers.any((m) => m.idMetier == _idMetier)
        ? _idMetier
        : null;
    final villeValide = villes.contains(_ville) ? _ville : null;
    final filtres = _service.filtrer(
      _tous,
      nom: _champ.text,
      idMetier: idMetierValide,
      ville: villeValide,
    );
    final aFiltresActifs =
        _champ.text.trim().isNotEmpty ||
        idMetierValide != null ||
        villeValide != null;

    return Scaffold(
      backgroundColor: FixitColors.fond,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.navyBlue,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Row(
          children: [
            FixItLogo.appBar(
              widthFactor: 0.144, // 0.12 * 1.2
              minWidth: 34,       // 28 * 1.2 = 33.6
              maxWidth: 48,       // 40 * 1.2 = 48
              maxHeight: 34,      // 28 * 1.2 = 33.6
            ),
            SizedBox(width: 8),
            Text(
              'Trouver un artisan',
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
      body: _chargement
          ? const Center(
              child: CircularProgressIndicator(color: FixitColors.orange),
            )
          : _erreur != null
          ? ErreurVue(message: _erreur!, onRetry: _charger)
          : RefreshIndicator(
              color: FixitColors.orange,
              onRefresh: _charger,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  const Text(
                    'Trouvez votre expert aujourd\u2019hui',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: FixitColors.navy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                          TextField(
                            controller: _champ,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Rechercher un artisan...',
                              hintStyle: const TextStyle(
                                color: FixitColors.gris,
                                fontSize: 14,
                              ),
                              prefixIcon: const Icon(
                                Icons.search,
                                color: FixitColors.orange,
                              ),
                              suffixIcon: _champ.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.close,
                                        size: 18,
                                        color: FixitColors.gris,
                                      ),
                                      onPressed: () {
                                        _champ.clear();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: FixitColors.bordure,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: FixitColors.orange,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _filtreDropdown<int>(
                                  icone: Icons.work_outline,
                                  indice: 'Métier',
                                  tousLibelle: 'Tous les métiers',
                                  valeur: idMetierValide,
                                  options: [
                                    for (final m in _metiers)
                                      DropdownMenuItem<int>(
                                        value: m.idMetier,
                                        child: Text(
                                          m.nomMetier,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) =>
                                      setState(() => _idMetier = v),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _filtreDropdown<String>(
                                  icone: Icons.location_on_outlined,
                                  indice: 'Ville',
                                  tousLibelle: 'Toutes les villes',
                                  valeur: villeValide,
                                  options: [
                                    for (final v in villes)
                                      DropdownMenuItem<String>(
                                        value: v,
                                        child: Text(
                                          v,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) => setState(() => _ville = v),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Artisans',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: FixitColors.navy,
                                ),
                              ),
                              Text(
                                '${filtres.length} résultat${filtres.length > 1 ? 's' : ''}',
                                style: const TextStyle(
                                  color: FixitColors.gris,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (filtres.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 32),
                              child: Column(
                                children: [
                                  const VideVue(
                                    icone: Icons.search_off,
                                    message:
                                        'Aucun artisan ne correspond à votre recherche.',
                                  ),
                                  if (aFiltresActifs)
                                    TextButton(
                                      onPressed: _reinitialiserFiltres,
                                      child: const Text(
                                        'Réinitialiser les filtres',
                                        style: TextStyle(
                                          color: FixitColors.orange,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            )
                          else
                            for (final a in filtres) _CarteArtisan(artisan: a),
                        ],
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _filtreDropdown<T>({
    required IconData icone,
    required String indice,
    required String tousLibelle,
    required T? valeur,
    required List<DropdownMenuItem<T>> options,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FixitColors.bordure),
      ),
      child: Row(
        children: [
          Icon(icone, size: 18, color: FixitColors.gris),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                isExpanded: true,
                value: valeur,
                hint: Text(
                  indice,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: FixitColors.gris, fontSize: 13.5),
                ),
                icon: const Icon(
                  Icons.keyboard_arrow_down,
                  color: FixitColors.gris,
                  size: 20,
                ),
                items: [
                  DropdownMenuItem<T>(
                    value: null,
                    child: Text(
                      tousLibelle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                  ...options,
                ],
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteArtisan extends StatelessWidget {
  const _CarteArtisan({required this.artisan});
  final ArtisanResume artisan;

  @override
  Widget build(BuildContext context) {
    return FixitCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DetailsArtisanPage(artisan: artisan),
        ),
      ),
      child: Row(
        children: [
          AvatarArtisan(nom: artisan.nom, photoUrl: artisan.photoProfil),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  artisan.nom,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: FixitColors.navy,
                  ),
                ),
                if (artisan.metiers.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final m in artisan.metiers) PillMetier(m.nomMetier),
                    ],
                  ),
                ],
                if (artisan.ville != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: FixitColors.gris,
                      ),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          artisan.ville!,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: FixitColors.gris,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.star_rounded,
                size: 18,
                color: FixitColors.orange,
              ),
              const SizedBox(width: 3),
              Text(
                artisan.noteAffichee,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: FixitColors.navy,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
