import 'package:flutter/material.dart';

import 'package:fix_it/features/client/reservations/reservations_page.dart';
import 'package:fix_it/models/reservation.dart';

/// Écran « Mes demandes » : réutilise la même logique et le même style que « Mes réservations ».
class MesDemandesPage extends StatelessWidget {
  const MesDemandesPage({super.key, this.onOuvrirChat, this.onEvaluer});

  final void Function(Reservation reservation)? onOuvrirChat;
  final void Function(Reservation reservation)? onEvaluer;

  @override
  Widget build(BuildContext context) {
    return ReservationsPage(
      titre: 'Mes demandes',
      onOuvrirChat: onOuvrirChat,
      onEvaluer: onEvaluer,
    );
  }
}
