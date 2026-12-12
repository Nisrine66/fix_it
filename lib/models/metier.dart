/// Metier, table public.metiers (id_metier, nom_metier).
class Metier {
  const Metier({required this.idMetier, required this.nomMetier});

  final int idMetier;
  final String nomMetier;

  factory Metier.fromMap(Map<String, dynamic> map) {
    return Metier(
      idMetier: entierSupabase(map['id_metier']),
      nomMetier: (map['nom_metier'] as String?)?.trim() ?? '',
    );
  }

  /// Alias utilise par les autres parties du projet.
  factory Metier.fromJson(Map<String, dynamic> json) => Metier.fromMap(json);

  Map<String, dynamic> toMap() => {
        'id_metier': idMetier,
        'nom_metier': nomMetier,
      };

  /// Alias utilise par les autres parties du projet.
  Map<String, dynamic> toJson() => toMap();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Metier &&
          runtimeType == other.runtimeType &&
          idMetier == other.idMetier;

  @override
  int get hashCode => idMetier.hashCode;
}

/// Les entiers Postgres (int8) arrivent parfois en int, parfois en num.
int entierSupabase(dynamic valeur) {
  if (valeur is int) return valeur;
  if (valeur is num) return valeur.toInt();
  return int.parse(valeur.toString());
}
