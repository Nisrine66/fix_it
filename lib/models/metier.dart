/// Modèle de données correspondant à la table Supabase `public.metiers`.
class Metier {
  const Metier({
    required this.idMetier,
    required this.nomMetier,
  });

  final int idMetier;
  final String nomMetier;

  factory Metier.fromJson(Map<String, dynamic> json) {
    return Metier(
      idMetier: (json['id_metier'] as num).toInt(),
      nomMetier: json['nom_metier'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id_metier': idMetier,
      'nom_metier': nomMetier,
    };
  }
}
