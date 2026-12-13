import 'package:material_ui/material_ui.dart';

import 'package:fix_it/features/client/evaluations/evaluation_page.dart';
import 'package:fix_it/features/client/messages/messages_page.dart';
import 'package:fix_it/models/reservation.dart';

String _deux(int n) => n.toString().padLeft(2, '0');

/// Ouvre la discussion avec l'artisan de cette demande.
void ouvrirChat(BuildContext context, Reservation r) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => MessagesPage(
        idArtisan: r.demande.artisanId,
        nomArtisan: r.nomArtisan,
        metierArtisan: r.nomsMetiers.join(', '),
        photoArtisan: r.photoProfil,
        idDemande: r.demande.idDemande,
      ),
    ),
  );
}

/// Ouvre l'evaluation de l'artisan pour cette demande.
void evaluer(BuildContext context, Reservation r) {
  final d = r.demande.dateDemande;
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => EvaluationPage(
        idArtisan: r.demande.artisanId,
        nomArtisan: r.nomArtisan,
        metier: r.nomsMetiers.join(', '),
        ville: r.villeArtisan ?? '',
        photoArtisan: r.photoProfil,
        titreService: r.demande.description,
        dateIntervention: '${_deux(d.day)}/${_deux(d.month)}/${d.year}',
        montant: 0,
        idDemande: r.demande.idDemande,
      ),
    ),
  );
}
