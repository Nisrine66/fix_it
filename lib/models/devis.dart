/// Statut d'un devis dans la table Supabase `public.devis`.
enum StatutDevis {
  enAttente('en_attente', 'En attente'),
  accepte('accepte', 'Accepté'),
  refuse('refuse', 'Refusé');

  /// Valeur stockée dans Supabase (`statut`).
  final String value;

  /// Libellé affiché à l'écran.
  final String label;

  const StatutDevis(this.value, this.label);

  /// Convertit une chaîne Supabase en [StatutDevis].
  static StatutDevis fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    return switch (normalized) {
      'accepte' || 'accepté' => StatutDevis.accepte,
      'refuse' || 'refusé' => StatutDevis.refuse,
      _ => StatutDevis.enAttente,
    };
  }
}

/// Modèle correspondant à la table Supabase `public.devis`.
///
/// Colonnes SQL : `id_devis`, `date_creation`, `titre`, `description`, `prix`,
/// `statut`, `demande_id`, `artisan_id`, `client_id`.
class Devis {
  const Devis({
    this.idDevis,
    required this.dateCreation,
    required this.titre,
    this.description = '',
    required this.prix,
    this.statut = StatutDevis.enAttente,
    this.demandeId,
    required this.artisanId,
    required this.clientId,
    this.nomArtisan,
    this.metierArtisan,
    this.photoArtisan,
    this.villeArtisan,
    this.demandeDescription,
  });

  final int? idDevis;
  final DateTime dateCreation;
  final String titre;
  final String description;

  /// Prix total proposé en MAD.
  final double prix;
  final StatutDevis statut;
  final int? demandeId;
  final String artisanId;
  final String clientId;

  // Champs enrichis côté service (utilisateurs + métiers + demandes).
  final String? nomArtisan;
  final String? metierArtisan;
  final String? photoArtisan;
  final String? villeArtisan;
  final String? demandeDescription;

  // Alias de compatibilité.
  String get titreService => titre;
  double get montant => prix;
  int? get idDemande => demandeId;
  String get idArtisan => artisanId;
  String get idClient => clientId;

  factory Devis.fromJson(Map<String, dynamic> json) {
    final rawPrix = json['prix'] ?? json['montant'] ?? 0;
    final rawDate = json['date_creation']?.toString();

    return Devis(
      idDevis: _parseIntOrNull(json['id_devis']),
      dateCreation: rawDate != null
          ? DateTime.tryParse(rawDate)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
      titre: (json['titre'] ?? json['titre_service'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      prix: rawPrix is num
          ? rawPrix.toDouble()
          : double.tryParse(rawPrix.toString()) ?? 0,
      statut: StatutDevis.fromString(json['statut']?.toString()),
      demandeId: _parseIntOrNull(json['demande_id'] ?? json['id_demande']),
      artisanId: (json['artisan_id'] ?? json['id_artisan'] ?? '').toString(),
      clientId: (json['client_id'] ?? json['id_client'] ?? '').toString(),
      nomArtisan: json['nom_artisan'] as String?,
      metierArtisan: json['metier_artisan'] as String?,
      photoArtisan: json['photo_artisan'] as String?,
      villeArtisan: json['ville_artisan'] as String?,
      demandeDescription: json['demande_description'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (idDevis != null) 'id_devis': idDevis,
      'date_creation': dateCreation.toUtc().toIso8601String(),
      'titre': titre,
      'description': description,
      'prix': prix,
      'statut': statut.value,
      if (demandeId != null) 'demande_id': demandeId,
      'artisan_id': artisanId,
      'client_id': clientId,
    };
  }

  Devis copyWith({
    int? idDevis,
    DateTime? dateCreation,
    String? titre,
    String? description,
    double? prix,
    StatutDevis? statut,
    int? demandeId,
    String? artisanId,
    String? clientId,
    String? nomArtisan,
    String? metierArtisan,
    String? photoArtisan,
    String? villeArtisan,
    String? demandeDescription,
  }) {
    return Devis(
      idDevis: idDevis ?? this.idDevis,
      dateCreation: dateCreation ?? this.dateCreation,
      titre: titre ?? this.titre,
      description: description ?? this.description,
      prix: prix ?? this.prix,
      statut: statut ?? this.statut,
      demandeId: demandeId ?? this.demandeId,
      artisanId: artisanId ?? this.artisanId,
      clientId: clientId ?? this.clientId,
      nomArtisan: nomArtisan ?? this.nomArtisan,
      metierArtisan: metierArtisan ?? this.metierArtisan,
      photoArtisan: photoArtisan ?? this.photoArtisan,
      villeArtisan: villeArtisan ?? this.villeArtisan,
      demandeDescription: demandeDescription ?? this.demandeDescription,
    );
  }

  static int? _parseIntOrNull(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
