/// Modèle de données correspondant à la table Supabase `public.utilisateurs`.
class Utilisateur {
  const Utilisateur({
    required this.id,
    required this.nom,
    required this.prenom,
    required this.role,
    this.ville,
    this.cin,
    this.telephone,
    this.sexe,
    this.photoProfil,
  });

  final String id;
  final String nom;
  final String prenom;
  final String role;
  final String? ville;
  final String? cin;
  final String? telephone;
  final String? sexe;
  final String? photoProfil;

  factory Utilisateur.fromJson(Map<String, dynamic> json) {
    return Utilisateur(
      id: json['id'] as String,
      nom: (json['nom'] as String?) ?? '',
      prenom: (json['prenom'] as String?) ?? '',
      role: (json['role'] as String?) ?? 'client',
      ville: json['ville'] as String?,
      cin: json['cin'] as String?,
      telephone: json['telephone'] as String?,
      sexe: json['sexe'] as String?,
      photoProfil: json['photo_profil'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nom': nom,
      'prenom': prenom,
      'role': role,
      'ville': ville,
      'cin': cin,
      'telephone': telephone,
      'sexe': sexe,
      'photo_profil': photoProfil,
    };
  }
}
