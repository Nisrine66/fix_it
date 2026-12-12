/// Modèle de données correspondant à la table Supabase `public.artisans`.
class Artisan {
  const Artisan({
    required this.id,
    this.description,
    this.localisation,
    this.disponibilite = true,
    this.autreMetier,
  });

  final String id;
  final String? description;
  final String? localisation;
  final bool disponibilite;
  final String? autreMetier;

  factory Artisan.fromJson(Map<String, dynamic> json) {
    return Artisan(
      id: json['id'] as String,
      description: json['description'] as String?,
      localisation: json['localisation'] as String?,
      disponibilite: (json['disponibilite'] as bool?) ?? true,
      autreMetier: json['autre_metier'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'description': description,
      'localisation': localisation,
      'disponibilite': disponibilite,
      'autre_metier': autreMetier,
    };
  }
}
