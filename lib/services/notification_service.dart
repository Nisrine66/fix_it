// Service d'accès aux données pour la table `notifications`
// (lecture, marquage comme lu, écoute temps réel).
//
// Les notifications de l'artisan connecté sont celles dont `artisan_id`
// est égal à son identifiant (auth.uid()).
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/notification.dart';

class NotificationService {
  NotificationService([SupabaseClient? client])
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;
  static const String _table = 'notifications';

  String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw StateError('Utilisateur non connecté');
    return id;
  }

  /// Toutes les notifications, de la plus récente à la plus ancienne.
  Future<List<AppNotification>> fetchAll() async {
    final rows = await _db
        .from(_table)
        .select()
        .eq('artisan_id', _uid)
        .order('date_envoi', ascending: false);
    return rows.map(AppNotification.fromJson).toList();
  }

  /// Uniquement les notifications non lues.
  Future<List<AppNotification>> fetchUnread() async {
    final rows = await _db
        .from(_table)
        .select()
        .eq('artisan_id', _uid)
        .eq('lu', false)
        .order('date_envoi', ascending: false);
    return rows.map(AppNotification.fromJson).toList();
  }

  Future<void> markAsRead(int id) async {
    await _db
        .from(_table)
        .update({'lu': true})
        .eq('id_notification', id)
        .eq('artisan_id', _uid);
  }

  Future<void> markAllAsRead() async {
    await _db
        .from(_table)
        .update({'lu': true})
        .eq('artisan_id', _uid)
        .eq('lu', false);
  }

  /// Suppression : nécessite une politique RLS DELETE sur `notifications`.
  /// Si elle n'existe pas, l'erreur remonte à l'appelant.
  Future<void> delete(int id) async {
    await _db
        .from(_table)
        .delete()
        .eq('id_notification', id)
        .eq('artisan_id', _uid);
  }

  /// Temps réel : appelle [onNew] à chaque nouvelle notification de l'artisan.
  /// La table doit appartenir à la publication `supabase_realtime`.
  /// Appeler [unsubscribe] dans dispose().
  RealtimeChannel subscribe(void Function(AppNotification n) onNew) {
    final uid = _uid;
    return _db
        .channel('notifications_$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: _table,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'artisan_id',
            value: uid,
          ),
          callback: (payload) =>
              onNew(AppNotification.fromJson(payload.newRecord)),
        )
        .subscribe();
  }

  Future<void> unsubscribe(RealtimeChannel channel) =>
      _db.removeChannel(channel);
}
