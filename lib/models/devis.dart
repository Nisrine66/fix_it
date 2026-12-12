// Modèle de données pour les devis entre clients et artisans.
// Prévu pour une future table ou extension du schéma Supabase.
/// Statut possible d'un devis.
enum StatutDevis {
  enAttente('En attente'),
  accepte('Accepté'),
  refuse('Refusé');

  /// Valeur stockée dans Supabase (colonne `statut`).
  final String value;
  const StatutDevis(this.value);

  /// Convertit une chaîne Supabase en [StatutDevis].
  /// Retourne [StatutDevis.enAttente] si la valeur est nulle ou inconnue.
  static StatutDevis fromString(String? value) {
    return StatutDevis.values.firstWhere(
          (s) => s.value == value,
      orElse: () => StatutDevis.enAttente,
    );
  }
}

/// Modèle d'un devis envoyé par un artisan à un client.
/// Correspond à la table Supabase `devis`.
class Devis {
  final int? idDevis;
  final int? idDemande;
  final String idClient;
  final String idArtisan;

  /// Champs d'affichage (non stockés dans `devis`, issus d'une jointure).
  final String? nomArtisan;
  final String? metierArtisan;

  final String titreService;
  final String description;

  /// Prix total en MAD.
  final double montant;
  final DateTime dateCreation;
  final DateTime? dateValidite;
  final StatutDevis statut;

  const Devis({
    this.idDevis,
    this.idDemande,
    required this.idClient,
    required this.idArtisan,
    this.nomArtisan,
    this.metierArtisan,
    required this.titreService,
    this.description = '',
    required this.montant,
    required this.dateCreation,
    this.dateValidite,
    this.statut = StatutDevis.enAttente,
  });

  /// Construit un [Devis] depuis une ligne Supabase.
  /// Si la requête utilise une jointure (ex. `artisans(nom, metier)`),
  /// les infos de l'artisan sont lues depuis `json['artisans']`.
  factory Devis.fromJson(Map<String, dynamic> json) {
    final artisan = json['artisans'] is Map<String, dynamic>
        ? json['artisans'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return Devis(
      idDevis: json['id_devis'] as int?,
      idDemande: json['id_demande'] as int?,
      idClient: json['id_client'].toString(),
      idArtisan: json['id_artisan'].toString(),
      nomArtisan: (json['nom_artisan'] ?? artisan['nom']) as String?,
      metierArtisan: (json['metier_artisan'] ?? artisan['metier']) as String?,
      titreService: (json['titre_service'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      montant: (json['montant'] as num?)?.toDouble() ?? 0,
      dateCreation: json['date_creation'] != null
          ? DateTime.parse(json['date_creation'] as String)
          : DateTime.now(),
      dateValidite: json['date_validite'] != null
          ? DateTime.parse(json['date_validite'] as String)
          : null,
      statut: StatutDevis.fromString(json['statut'] as String?),
    );
  }

  /// Map prête pour `insert()` / `update()`.
  /// Les champs d'affichage (nom/métier) ne sont volontairement pas inclus.
  Map<String, dynamic> toJson() {
    return {
      if (idDevis != null) 'id_devis': idDevis,
      if (idDemande != null) 'id_demande': idDemande,
      'id_client': idClient,
      'id_artisan': idArtisan,
      'titre_service': titreService,
      'description': description,
      'montant': montant,
      'date_creation': dateCreation.toIso8601String(),
      if (dateValidite != null) 'date_validite': dateValidite!.toIso8601String(),
      'statut': statut.value,
    };
  }

  Devis copyWith({
    int? idDevis,
    int? idDemande,
    String? idClient,
    String? idArtisan,
    String? nomArtisan,
    String? metierArtisan,
    String? titreService,
    String? description,
    double? montant,
    DateTime? dateCreation,
    DateTime? dateValidite,
    StatutDevis? statut,
  }) {
    return Devis(
      idDevis: idDevis ?? this.idDevis,
      idDemande: idDemande ?? this.idDemande,
      idClient: idClient ?? this.idClient,
      idArtisan: idArtisan ?? this.idArtisan,
      nomArtisan: nomArtisan ?? this.nomArtisan,
      metierArtisan: metierArtisan ?? this.metierArtisan,
      titreService: titreService ?? this.titreService,
      description: description ?? this.description,
      montant: montant ?? this.montant,
      dateCreation: dateCreation ?? this.dateCreation,
      dateValidite: dateValidite ?? this.dateValidite,
      statut: statut ?? this.statut,
    );
  }
}