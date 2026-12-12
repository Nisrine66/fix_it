// Modèle de données correspondant à la table Supabase `public.messages`.
// Champs prévus : id_message, date_message, contenu, demande_id, sender_id.
/// Modèle d'un message échangé entre un client et un artisan.
/// Correspond à la table Supabase `messages`.
class Message {
  final int? idMessage;
  final String contenu;
  final DateTime dateMessage;
  final String idExpediteur;
  final String idDestinataire;

  /// Intervention liée à la discussion (optionnel).
  final int? idDemande;

  /// `true` si le destinataire a lu le message.
  final bool lu;

  const Message({
    this.idMessage,
    required this.contenu,
    required this.dateMessage,
    required this.idExpediteur,
    required this.idDestinataire,
    this.idDemande,
    this.lu = false,
  });

  /// Construit un [Message] depuis une ligne Supabase.
  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      idMessage: json['id_message'] as int?,
      contenu: (json['contenu'] as String?) ?? '',
      dateMessage: json['date_message'] != null
          ? DateTime.parse(json['date_message'] as String)
          : DateTime.now(),
      idExpediteur: json['id_expediteur'].toString(),
      idDestinataire: json['id_destinataire'].toString(),
      idDemande: json['id_demande'] as int?,
      lu: (json['lu'] as bool?) ?? false,
    );
  }

  /// Map prête pour `insert()` / `update()`.
  /// `id_message` est omis s'il est nul (auto-incrément côté base).
  Map<String, dynamic> toJson() {
    return {
      if (idMessage != null) 'id_message': idMessage,
      'contenu': contenu,
      'date_message': dateMessage.toUtc().toIso8601String(),
      'id_expediteur': idExpediteur,
      'id_destinataire': idDestinataire,
      if (idDemande != null) 'id_demande': idDemande,
      'lu': lu,
    };
  }

  Message copyWith({
    int? idMessage,
    String? contenu,
    DateTime? dateMessage,
    String? idExpediteur,
    String? idDestinataire,
    int? idDemande,
    bool? lu,
  }) {
    return Message(
      idMessage: idMessage ?? this.idMessage,
      contenu: contenu ?? this.contenu,
      dateMessage: dateMessage ?? this.dateMessage,
      idExpediteur: idExpediteur ?? this.idExpediteur,
      idDestinataire: idDestinataire ?? this.idDestinataire,
      idDemande: idDemande ?? this.idDemande,
      lu: lu ?? this.lu,
    );
  }
}