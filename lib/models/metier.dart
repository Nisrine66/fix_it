/// Métier, table `public.metiers` (`id_metier`, `nom_metier`).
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
}

/// Les entiers Postgres (`int8`) arrivent parfois en `int`, parfois en `num`.
int entierSupabase(dynamic valeur) {
  if (valeur is int) return valeur;
  if (valeur is num) return valeur.toInt();
  return int.parse(valeur.toString());
}
