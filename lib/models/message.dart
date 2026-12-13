/// Modèle correspondant à la table Supabase `public.messages`.
///
/// Colonnes SQL : `id_message`, `date_message`, `contenu`, `demande_id`,
/// `sender_id`.
class Message {
  const Message({
    this.idMessage,
    required this.contenu,
    required this.dateMessage,
    required this.demandeId,
    required this.senderId,
  });

  final int? idMessage;
  final String contenu;
  final DateTime dateMessage;
  final int demandeId;
  final String senderId;

  factory Message.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date_message']?.toString();
    return Message(
      idMessage: _parseIntOrNull(json['id_message']),
      contenu: (json['contenu'] ?? '').toString(),
      dateMessage: rawDate != null
          ? DateTime.tryParse(rawDate)?.toLocal() ?? DateTime.now()
          : DateTime.now(),
      demandeId: _parseIntOrNull(json['demande_id']) ?? 0,
      senderId: (json['sender_id'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (idMessage != null) 'id_message': idMessage,
      'contenu': contenu,
      'date_message': dateMessage.toUtc().toIso8601String(),
      'demande_id': demandeId,
      'sender_id': senderId,
    };
  }

  Message copyWith({
    int? idMessage,
    String? contenu,
    DateTime? dateMessage,
    int? demandeId,
    String? senderId,
  }) {
    return Message(
      idMessage: idMessage ?? this.idMessage,
      contenu: contenu ?? this.contenu,
      dateMessage: dateMessage ?? this.dateMessage,
      demandeId: demandeId ?? this.demandeId,
      senderId: senderId ?? this.senderId,
    );
  }

  static int? _parseIntOrNull(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}

/// Conversation client basée sur une demande réelle entre le client et l'artisan.
class ClientConversation {
  const ClientConversation({
    required this.demandeId,
    required this.demandeDescription,
    required this.demandeStatut,
    required this.dateDemande,
    required this.artisanId,
    required this.nomArtisan,
    this.metierArtisan = '',
    this.photoArtisan,
    this.villeArtisan,
    this.enLigne = false,
    this.lastMessage,
    this.messageCount = 0,
  });

  final int demandeId;
  final String demandeDescription;
  final String demandeStatut;
  final DateTime dateDemande;
  final String artisanId;
  final String nomArtisan;
  final String metierArtisan;
  final String? photoArtisan;
  final String? villeArtisan;
  final bool enLigne;
  final Message? lastMessage;
  final int messageCount;

  DateTime get lastActivity => lastMessage?.dateMessage ?? dateDemande;
}
