/// Demande de réservation, table `public.demandes`.
///
/// Statuts réels : `en_attente`, `en_cours`, `cloture`, `refusee`.
/// À l'écran, `en_cours` se lit « Confirmée ».
class Demande {
  const Demande({
    required this.idDemande,
    required this.dateDemande,
    this.dateIntervention,
    required this.statut,
    required this.description,
    required this.artisanId,
    required this.clientId,
  });

  static const String enAttente = 'en_attente';
  static const String enCours = 'en_cours';
  static const String cloture = 'cloture';
  static const String refusee = 'refusee';

  final int idDemande;
  final DateTime dateDemande;
  final DateTime? dateIntervention;
  final String statut;
  final String description;
  final String artisanId;
  final String clientId;

  bool get peutAnnuler => statut == enAttente;

  /// Le chat n'est proposé qu'une fois la demande acceptée.
  bool get peutOuvrirChat => statut == enCours;

  /// L'évaluation n'est proposée qu'une fois l'intervention clôturée.
  bool get peutEvaluer => statut == cloture;

  String get libelleStatut {
    switch (statut) {
      case enAttente:
        return 'En attente';
      case enCours:
        return 'Confirmée';
      case refusee:
        return 'Refusée';
      case cloture:
        return 'Clôturée';
      default:
        return statut;
    }
  }

  factory Demande.fromMap(Map<String, dynamic> map) {
    final brut = map['date_demande'];
    final brutIntervention = map['date_intervention'];
    return Demande(
      idDemande: _entier(map['id_demande']),
      dateDemande: brut == null
          ? DateTime.now()
          : DateTime.parse(brut.toString()).toLocal(),
      dateIntervention: brutIntervention == null
          ? null
          : DateTime.tryParse(brutIntervention.toString())?.toLocal(),
      statut: (map['statut'] as String?) ?? enAttente,
      description: (map['description'] ?? '').toString(),
      artisanId: map['artisan_id'].toString(),
      clientId: map['client_id'].toString(),
    );
  }
}

int _entier(dynamic valeur) {
  if (valeur is int) return valeur;
  if (valeur is num) return valeur.toInt();
  return int.parse(valeur.toString());
}
