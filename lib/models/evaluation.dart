/// Modèle correspondant à la table Supabase `public.evaluations`.
///
/// Colonnes SQL : `id_evaluation`, `note`, `commentaire`, `date_evaluation`,
/// `client_id`, `artisan_id`, `demande_id`.
class Evaluation {
  const Evaluation({
    this.idEvaluation,
    required this.note,
    this.commentaire = '',
    required this.dateEvaluation,
    required this.clientId,
    required this.artisanId,
    required this.demandeId,
    this.pointsPositifs = const [],
  });

  final int? idEvaluation;

  /// Note entre 1.0 et 5.0.
  final double note;

  /// Commentaire libre du client (optionnel).
  final String commentaire;
  final DateTime dateEvaluation;
  final String clientId;
  final String artisanId;
  final int demandeId;

  /// Tags sélectionnés dans l'UI (stockés de manière lisible dans
  /// `commentaire` s'ils sont renseignés, car la table ne possède pas de
  /// colonne dédiée).
  final List<String> pointsPositifs;

  static const String _tagsPrefix = 'Points forts : ';

  factory Evaluation.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date_evaluation']?.toString();
    final rawComment = (json['commentaire'] ?? '').toString().trim();
    final parsed = parseCommentWithTags(rawComment);

    return Evaluation(
      idEvaluation: _parseIntOrNull(json['id_evaluation']),
      note: (json['note'] as num?)?.toDouble() ?? 0,
      commentaire: parsed.comment,
      dateEvaluation: rawDate != null
          ? DateTime.tryParse(rawDate)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
      clientId: (json['client_id'] ?? '').toString(),
      artisanId: (json['artisan_id'] ?? '').toString(),
      demandeId: _parseIntOrNull(json['demande_id']) ?? 0,
      pointsPositifs: parsed.tags,
    );
  }

  /// Convertit l'évaluation vers les colonnes exactes de `public.evaluations`.
  Map<String, dynamic> toJson() {
    final formattedComment = formatCommentWithTags(commentaire, pointsPositifs);
    return <String, dynamic>{
      if (idEvaluation != null) 'id_evaluation': idEvaluation,
      'note': note,
      'commentaire': formattedComment.isEmpty ? null : formattedComment,
      'date_evaluation': dateEvaluation.toUtc().toIso8601String(),
      'client_id': clientId,
      'artisan_id': artisanId,
      'demande_id': demandeId,
    };
  }

  Evaluation copyWith({
    int? idEvaluation,
    double? note,
    String? commentaire,
    DateTime? dateEvaluation,
    String? clientId,
    String? artisanId,
    int? demandeId,
    List<String>? pointsPositifs,
  }) {
    return Evaluation(
      idEvaluation: idEvaluation ?? this.idEvaluation,
      note: note ?? this.note,
      commentaire: commentaire ?? this.commentaire,
      dateEvaluation: dateEvaluation ?? this.dateEvaluation,
      clientId: clientId ?? this.clientId,
      artisanId: artisanId ?? this.artisanId,
      demandeId: demandeId ?? this.demandeId,
      pointsPositifs: pointsPositifs ?? this.pointsPositifs,
    );
  }

  /// Assemble proprement les points forts et le commentaire libre dans `commentaire`.
  static String formatCommentWithTags(String comment, List<String> tags) {
    final cleanComment = comment.trim();
    final cleanTags = tags.map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
    if (cleanTags.isEmpty) return cleanComment;
    final header = '$_tagsPrefix${cleanTags.join(' • ')}';
    if (cleanComment.isEmpty) return header;
    return '$header\n$cleanComment';
  }

  /// Sépare la ligne `Points forts : ...` du commentaire libre si présente.
  static ({List<String> tags, String comment}) parseCommentWithTags(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(_tagsPrefix)) {
      return (tags: const [], comment: trimmed);
    }
    final firstBreak = trimmed.indexOf('\n');
    final firstLine =
        firstBreak == -1 ? trimmed : trimmed.substring(0, firstBreak);
    final rest = firstBreak == -1 ? '' : trimmed.substring(firstBreak + 1).trim();
    final tagsPart = firstLine.substring(_tagsPrefix.length);
    final tags = tagsPart
        .split('•')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return (tags: tags, comment: rest);
  }

  static int? _parseIntOrNull(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  @override
  String toString() =>
      'Evaluation(id: $idEvaluation, note: $note, artisan: $artisanId, demande: $demandeId)';
}
