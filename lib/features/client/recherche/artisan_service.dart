import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fix_it/features/client/recherche/artisan_resume.dart';
import 'package:fix_it/models/metier.dart';

/// Lecture des artisans pour l'écran de recherche et la fiche détail.
///
/// Plusieurs select simples, assemblés en Dart : pas de jointure PostgREST
/// dont le nom dépend des clés étrangères.
class ArtisanService {
  ArtisanService({SupabaseClient? client}) : _clientForce = client;

  final SupabaseClient? _clientForce;

  SupabaseClient get _client {
    final force = _clientForce;
    if (force != null) return force;
    try {
      return Supabase.instance.client;
    } catch (_) {
      throw Exception('Supabase n\'est pas initialisé.');
    }
  }

  Future<List<Metier>> listerMetiers() {
    return _appeler(() async {
      _exigerSession();
      final rows = await _client
          .from('metiers')
          .select('id_metier, nom_metier')
          .order('nom_metier');
      final metiers = [
        for (final row in rows)
          Metier.fromMap(Map<String, dynamic>.from(row as Map)),
      ];
      metiers.removeWhere((metier) => metier.nomMetier.isEmpty);
      return metiers;
    });
  }

  Future<List<ArtisanResume>> listerTous() {
    return _appeler(_chargerTous);
  }

  /// Filtre déjà chargé : la saisie du nom ne relance pas le réseau.
  List<ArtisanResume> filtrer(
    List<ArtisanResume> artisans, {
    String nom = '',
    int? idMetier,
    String? ville,
  }) {
    final recherche = nom.trim().toLowerCase();
    final villeChoisie = ville?.trim();
    return [
      for (final artisan in artisans)
        if (_correspond(artisan, recherche, idMetier, villeChoisie)) artisan,
    ];
  }

  List<String> villesDe(List<ArtisanResume> artisans) {
    final villes = <String>{
      for (final artisan in artisans)
        if (artisan.ville != null && artisan.ville!.isNotEmpty) artisan.ville!,
    }.toList();
    villes.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return villes;
  }

  Future<ArtisanResume> chargerParId(String artisanId) async {
    final artisans = await listerTous();
    for (final artisan in artisans) {
      if (artisan.id == artisanId) return artisan;
    }
    throw Exception('Artisan introuvable.');
  }

  Future<List<AvisArtisan>> listerAvis(String artisanId) {
    return _appeler(() async {
      _exigerSession();
      final rows = await _client
          .from('evaluations')
          .select('note, commentaire, date_evaluation, client_id')
          .eq('artisan_id', artisanId)
          .order('date_evaluation', ascending: false);

      final clientIds = <String>{
        for (final row in rows)
          Map<String, dynamic>.from(row as Map)['client_id'].toString(),
      }.toList();

      final noms = <String, String>{};
      if (clientIds.isNotEmpty) {
        final utilisateurs = await _client
            .from('utilisateurs')
            .select('id, nom')
            .inFilter('id', clientIds);
        for (final ligne in utilisateurs) {
          final map = Map<String, dynamic>.from(ligne as Map);
          final nom = (map['nom'] as String?)?.trim();
          noms[map['id'].toString()] = (nom == null || nom.isEmpty)
              ? 'Client'
              : nom;
        }
      }

      return [
        for (final row in rows)
          _avis(Map<String, dynamic>.from(row as Map), noms),
      ];
    });
  }

  Future<List<ArtisanResume>> _chargerTous() async {
    _exigerSession();
    final resultats = await Future.wait<List<dynamic>>([
      _client
          .from('artisans')
          .select('id, description, localisation, disponibilite'),
      _client
          .from('utilisateurs')
          .select('id, nom, ville, telephone, photo_profil')
          .eq('role', 'artisan'),
      _client.from('artisan_metiers').select('artisan_id, metier_id'),
      _client.from('metiers').select('id_metier, nom_metier'),
      _client.from('evaluations').select('artisan_id, note'),
    ]);

    final artisans = resultats[0];
    final utilisateurs = resultats[1];
    final liens = resultats[2];
    final metiers = resultats[3];
    final notes = resultats[4];

    final utilisateurParId = <String, Map<String, dynamic>>{};
    for (final ligne in utilisateurs) {
      final map = Map<String, dynamic>.from(ligne as Map);
      utilisateurParId[map['id'].toString()] = map;
    }

    final metierParId = <int, Metier>{};
    for (final ligne in metiers) {
      final metier = Metier.fromMap(Map<String, dynamic>.from(ligne as Map));
      metierParId[metier.idMetier] = metier;
    }

    final metiersParArtisan = <String, List<Metier>>{};
    for (final ligne in liens) {
      final map = Map<String, dynamic>.from(ligne as Map);
      final metier = metierParId[entierSupabase(map['metier_id'])];
      if (metier == null || metier.nomMetier.isEmpty) continue;
      metiersParArtisan
          .putIfAbsent(map['artisan_id'].toString(), () => [])
          .add(metier);
    }
    for (final liste in metiersParArtisan.values) {
      liste.sort(
        (a, b) =>
            a.nomMetier.toLowerCase().compareTo(b.nomMetier.toLowerCase()),
      );
    }

    final sommeParArtisan = <String, double>{};
    final nombreParArtisan = <String, int>{};
    for (final ligne in notes) {
      final map = Map<String, dynamic>.from(ligne as Map);
      if (map['note'] == null || map['artisan_id'] == null) continue;
      final id = map['artisan_id'].toString();
      final note = map['note'] is num
          ? (map['note'] as num).toDouble()
          : double.parse(map['note'].toString());
      sommeParArtisan[id] = (sommeParArtisan[id] ?? 0) + note;
      nombreParArtisan[id] = (nombreParArtisan[id] ?? 0) + 1;
    }

    final resumes = <ArtisanResume>[];
    for (final ligne in artisans) {
      final map = Map<String, dynamic>.from(ligne as Map);
      final id = map['id'].toString();
      final utilisateur = utilisateurParId[id];
      if (utilisateur == null) continue;
      final nombre = nombreParArtisan[id] ?? 0;
      resumes.add(
        ArtisanResume(
          id: id,
          nom: _nom(utilisateur['nom']),
          ville: _texte(utilisateur['ville']),
          telephone: _texte(utilisateur['telephone']),
          photoProfil: _texte(utilisateur['photo_profil']),
          description: _texte(map['description']),
          localisation: _texte(map['localisation']),
          disponibilite: map['disponibilite'] as bool? ?? true,
          metiers: List.unmodifiable(metiersParArtisan[id] ?? const []),
          noteMoyenne: nombre == 0 ? null : sommeParArtisan[id]! / nombre,
          nombreAvis: nombre,
        ),
      );
    }
    resumes.sort((a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()));
    return resumes;
  }

  bool _correspond(
    ArtisanResume artisan,
    String recherche,
    int? idMetier,
    String? ville,
  ) {
    if (recherche.isNotEmpty &&
        !artisan.nom.toLowerCase().contains(recherche)) {
      return false;
    }
    if (ville != null && ville.isNotEmpty && artisan.ville != ville) {
      return false;
    }
    if (idMetier != null &&
        !artisan.metiers.any((metier) => metier.idMetier == idMetier)) {
      return false;
    }
    return true;
  }

  AvisArtisan _avis(Map<String, dynamic> map, Map<String, String> noms) {
    final note = map['note'];
    final brut = map['date_evaluation'];
    final commentaire = _texte(map['commentaire']);
    return AvisArtisan(
      note: note is num ? note.toDouble() : double.parse(note.toString()),
      commentaire: commentaire,
      dateEvaluation: brut == null
          ? DateTime.now()
          : DateTime.parse(brut.toString()).toLocal(),
      nomClient: noms[map['client_id'].toString()] ?? 'Client',
    );
  }

  String _nom(dynamic valeur) {
    final texte = _texte(valeur);
    return texte ?? 'Artisan';
  }

  void _exigerSession() {
    if (_client.auth.currentUser == null) {
      throw Exception('Vous devez être connecté.');
    }
  }

  String? _texte(dynamic valeur) {
    if (valeur == null) return null;
    final texte = valeur.toString().trim();
    if (texte.isEmpty) return null;
    return texte;
  }

  Future<T> _appeler<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (erreur) {
      throw Exception(erreur.message);
    }
  }
}
