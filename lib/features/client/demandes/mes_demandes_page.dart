import 'package:material_ui/material_ui.dart';

import 'package:fix_it/features/client/reservations/reservations_page.dart';
import 'package:fix_it/models/reservation.dart';

/// Demandes pas encore acceptees : en attente ou refusees.
class MesDemandesPage extends StatelessWidget {
  const MesDemandesPage({super.key, this.onOuvrirChat, this.onEvaluer});

  final void Function(Reservation reservation)? onOuvrirChat;
  final void Function(Reservation reservation)? onEvaluer;

  @override
  Widget build(BuildContext context) {
    return ReservationsPage(
      titre: 'Mes demandes',
      statuts: const ['en_attente', 'refusee'],
      onOuvrirChat: onOuvrirChat,
      onEvaluer: onEvaluer,
    );
  }
}
