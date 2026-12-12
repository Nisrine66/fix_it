import 'package:fix_it/models/metier.dart';

/// Artisan tel qu'il apparaît dans la recherche et sur la fiche détail.
/// Le modèle `Artisan` de la Personne 1 n'est pas modifié : ceci est un
/// assemblage lecture seule (utilisateurs + artisans + métiers + note).
class ArtisanResume {
  const ArtisanResume({
    required this.id,
    required this.nom,
    required this.ville,
    required this.telephone,
    required this.photoProfil,
    required this.description,
    required this.localisation,
    required this.disponibilite,
    required this.metiers,
    required this.noteMoyenne,
    required this.nombreAvis,
  });

  final String id;
  final String nom;
  final String? ville;
  final String? telephone;
  final String? photoProfil;
  final String? description;
  final String? localisation;
  final bool disponibilite;
  final List<Metier> metiers;
  final double? noteMoyenne;
  final int nombreAvis;

  bool get estNouveau => noteMoyenne == null || nombreAvis == 0;

  /// « Nouveau » s'il n'y a aucun avis, sinon la moyenne sur une décimale.
  String get noteAffichee {
    if (estNouveau || noteMoyenne == null) return 'Nouveau';
    return noteMoyenne!.toStringAsFixed(1);
  }
}

/// Un avis affiché sur la fiche artisan (table `evaluations`).
class AvisArtisan {
  const AvisArtisan({
    required this.note,
    required this.commentaire,
    required this.dateEvaluation,
    required this.nomClient,
  });

  final double note;
  final String? commentaire;
  final DateTime dateEvaluation;
  final String nomClient;
}
