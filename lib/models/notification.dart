// Modèle de données correspondant à la table Supabase `public.notifications`.
// Colonnes : id_notification, contenu, date_envoi, lu, demande_id, artisan_id, client_id.
//
// Nommé `AppNotification` pour éviter le conflit avec la classe `Notification`
// du framework Flutter.
class AppNotification {
  final int id;
  final String contenu;
  final DateTime dateEnvoi;
  final bool lu;
  final int? demandeId;
  final String? artisanId;
  final String? clientId;

  const AppNotification({
    required this.id,
    required this.contenu,
    required this.dateEnvoi,
    this.lu = false,
    this.demandeId,
    this.artisanId,
    this.clientId,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: (json['id_notification'] as num).toInt(),
      contenu: (json['contenu'] ?? '').toString(),
      dateEnvoi:
          DateTime.tryParse((json['date_envoi'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
      lu: json['lu'] == true,
      demandeId: (json['demande_id'] as num?)?.toInt(),
      artisanId: json['artisan_id'] as String?,
      clientId: json['client_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id_notification': id,
        'contenu': contenu,
        'date_envoi': dateEnvoi.toUtc().toIso8601String(),
        'lu': lu,
        'demande_id': demandeId,
        'artisan_id': artisanId,
        'client_id': clientId,
      };

  AppNotification copyWith({bool? lu}) => AppNotification(
        id: id,
        contenu: contenu,
        dateEnvoi: dateEnvoi,
        lu: lu ?? this.lu,
        demandeId: demandeId,
        artisanId: artisanId,
        clientId: clientId,
      );
}
