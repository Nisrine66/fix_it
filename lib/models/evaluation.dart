// Modèle de données correspondant à la table Supabase `public.evaluations`.
// Champs prévus : id_evaluation, note (0 à 5), commentaire, date_evaluation, client_id, artisan_id, demande_id.

/// Modèle représentant l'évaluation d'un artisan par un client.
/// Correspond à la table Supabase `evaluations`.
class Evaluation {
  /// Clé primaire (générée par Supabase, donc nulle avant l'insertion).
  final int? idEvaluation;

  /// Note de 1.0 à 5.0.
  final double note;

  /// Commentaire libre du client (optionnel).
  final String commentaire;

  /// Date de création de l'évaluation.
  final DateTime dateEvaluation;

  /// Tags "points positifs" sélectionnés (optionnel).
  final List<String> pointsPositifs;

  /// Identifiant du client (UUID Supabase Auth).
  final String idClient;

  /// Identifiant de l'artisan évalué.
  final String idArtisan;

  /// Demande / intervention concernée (optionnel).
  final int? idDemande;

  const Evaluation({
    this.idEvaluation,
    required this.note,
    this.commentaire = '',
    required this.dateEvaluation,
    this.pointsPositifs = const [],
    required this.idClient,
    required this.idArtisan,
    this.idDemande,
  });

  /// Construit une [Evaluation] depuis une ligne Supabase.
  factory Evaluation.fromJson(Map<String, dynamic> json) {
    return Evaluation(
      idEvaluation: json['id_evaluation'] as int?,
      note: (json['note'] as num).toDouble(),
      commentaire: (json['commentaire'] as String?) ?? '',
      dateEvaluation: json['date_evaluation'] != null
          ? DateTime.parse(json['date_evaluation'] as String)
          : DateTime.now(),
      pointsPositifs: (json['points_positifs'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList() ??
          const [],
      idClient: json['id_client'].toString(),
      idArtisan: json['id_artisan'].toString(),
      idDemande: json['id_demande'] as int?,
    );
  }

  /// Convertit l'objet en Map prête pour `insert()` / `update()` Supabase.
  /// `id_evaluation` est omis s'il est nul (auto-incrément côté base).
  Map<String, dynamic> toJson() {
    return {
      if (idEvaluation != null) 'id_evaluation': idEvaluation,
      'note': note,
      'commentaire': commentaire,
      'date_evaluation': dateEvaluation.toIso8601String(),
      'points_positifs': pointsPositifs,
      'id_client': idClient,
      'id_artisan': idArtisan,
      if (idDemande != null) 'id_demande': idDemande,
    };
  }

  /// Retourne une copie avec les champs modifiés.
  Evaluation copyWith({
    int? idEvaluation,
    double? note,
    String? commentaire,
    DateTime? dateEvaluation,
    List<String>? pointsPositifs,
    String? idClient,
    String? idArtisan,
    int? idDemande,
  }) {
    return Evaluation(
      idEvaluation: idEvaluation ?? this.idEvaluation,
      note: note ?? this.note,
      commentaire: commentaire ?? this.commentaire,
      dateEvaluation: dateEvaluation ?? this.dateEvaluation,
      pointsPositifs: pointsPositifs ?? this.pointsPositifs,
      idClient: idClient ?? this.idClient,
      idArtisan: idArtisan ?? this.idArtisan,
      idDemande: idDemande ?? this.idDemande,
    );
  }

  @override
  String toString() =>
      'Evaluation(id: $idEvaluation, note: $note, artisan: $idArtisan, demande: $idDemande)';
}