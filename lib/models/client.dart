/// Modèle de données correspondant à la table Supabase `public.clients`.
class Client {
  const Client({
    required this.id,
    this.codePostal,
  });

  final String id;
  final String? codePostal;

  factory Client.fromJson(Map<String, dynamic> json) {
    return Client(
      id: json['id'] as String,
      codePostal: json['code_postal'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'code_postal': codePostal,
    };
  }
}
