import 'package:material_ui/material_ui.dart';

import 'package:fix_it/features/client/reservations/reservations_page.dart';
import 'package:fix_it/features/client/messages/messages_page.dart';
import 'package:fix_it/features/client/evaluations/evaluation_page.dart';
import 'package:fix_it/models/reservation.dart';

class MesDemandesPage extends StatelessWidget {
  const MesDemandesPage({super.key});

  void _ouvrirChat(BuildContext context, Reservation r) {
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

  void _evaluer(BuildContext context, Reservation r) {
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
          dateIntervention:
              '${r.demande.dateDemande.day}/${r.demande.dateDemande.month}/${r.demande.dateDemande.year}',
          idDemande: r.demande.idDemande,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ReservationsPage(
      titre: 'Mes demandes',
      onOuvrirChat: (r) => _ouvrirChat(context, r),
      onEvaluer: (r) => _evaluer(context, r),
    );
  }
}
