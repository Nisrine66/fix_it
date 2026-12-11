import 'package:fix_it/models/demande.dart';

/// Une réservation n'a pas de table : c'est une demande, plus les infos
/// utiles pour la carte (nom, photo, métiers, coordonnées de l'artisan).
class Reservation {
  const Reservation({
    required this.demande,
    required this.nomArtisan,
    required this.photoProfil,
    required this.nomsMetiers,
    this.villeArtisan,
    this.telephoneArtisan,
  });

  final Demande demande;
  final String nomArtisan;
  final String? photoProfil;
  final List<String> nomsMetiers;
  final String? villeArtisan;
  final String? telephoneArtisan;
}
