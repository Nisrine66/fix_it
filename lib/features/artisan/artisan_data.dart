// Helpers partagés de l'Espace Artisan (Personne 4).
//
// Schéma utilisé (voir supabase/README.md) :
//  utilisateurs(id, nom, role, ville, telephone, photo_profil, ...)
//  artisans(id, description, localisation, disponibilite)
//  metiers(id_metier, nom_metier) / artisan_metiers(artisan_id, metier_id)
//  demandes(id_demande, date_demande, statut, description, artisan_id, client_id)
//  messages(id_message, date_message, contenu, demande_id, sender_id)
//  evaluations(id_evaluation, note, commentaire, date_evaluation, client_id,
//              artisan_id, demande_id)
//  notifications(id_notification, contenu, date_envoi, lu, demande_id,
//                artisan_id, client_id)
//  devis : table NON existante → voir supabase/migrations/001_add_devis_table.sql
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/routes/app_routes.dart';
import '../../models/notification.dart';
import '../../services/notification_service.dart';
import '../../shared/widgets/fix_it_logo.dart';
import '../../shared/widgets/user_avatar.dart';

// ─────────────────────────── Style de l'Espace Artisan ───────────────────────
// Le thème global est bleu (AppTheme) ; la maquette artisan demande orange/rouge.
// Ces couleurs sont locales à l'Espace Artisan pour ne pas toucher au thème.
const Color kOrange = Color(0xFFFF7A00);
const Color kRed = Color(0xFFE53935);
const Color kBg = Color(0xFFF7F7F9);
const String kCurrency = 'MAD';

/// Nom du bucket Supabase Storage pour les photos de profil (à confirmer).
const String kAvatarBucket = 'avatars';

/// Fonction SQL (RPC) de suppression du compte — voir
/// supabase/migrations/002_delete_my_account.sql (proposition).
const String kDeleteAccountRpc = 'delete_my_account';

// ─────────────────────────── Accès Supabase ──────────────────────────────────
SupabaseClient get db => Supabase.instance.client;

String requireUid() {
  final id = db.auth.currentUser?.id;
  if (id == null) throw StateError('Utilisateur non connecté');
  return id;
}

/// Profils publics (colonnes non sensibles, sans `cin`) indexés par id.
Future<Map<String, Map<String, dynamic>>> fetchUsers(
    Iterable<dynamic> ids) async {
  final list = ids.whereType<String>().toSet().toList();
  if (list.isEmpty) return {};
  final rows = await db
      .from('utilisateurs')
      .select('id, nom, ville, telephone, photo_profil')
      .inFilter('id', list);
  return {
    for (final r in rows) r['id'] as String: Map<String, dynamic>.from(r)
  };
}

/// Métiers de l'artisan connecté (via artisan_metiers → metiers).
Future<List<String>> fetchMyMetiers() async {
  final rows = await db
      .from('artisan_metiers')
      .select('metiers(nom_metier)')
      .eq('artisan_id', requireUid());
  return [
    for (final r in rows)
      if ((r['metiers'] as Map?)?['nom_metier'] != null)
        (r['metiers'] as Map)['nom_metier'].toString()
  ];
}

String userName(Map<String, dynamic>? u, {String fallback = 'Client'}) {
  final s = (u?['nom'] ?? '').toString().trim();
  return s.isEmpty ? fallback : s;
}

// ─────────────────────────── Dates ───────────────────────────────────────────
DateTime? parseDate(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
String _two(int n) => n.toString().padLeft(2, '0');
String fmtDate(dynamic v) {
  final d = parseDate(v);
  return d == null ? '' : '${_two(d.day)}/${_two(d.month)}/${d.year}';
}

String fmtTime(dynamic v) {
  final d = parseDate(v);
  return d == null ? '' : '${_two(d.hour)}:${_two(d.minute)}';
}

// ─────────────────────────── Statuts de demande ──────────────────────────────
/// Enum `demande_statut` : en_attente | en_cours | cloture | refusee.
enum StatusKind { pending, inProgress, closed, refused }

StatusKind demandeKind(dynamic s) => switch (s?.toString()) {
      'en_cours' => StatusKind.inProgress,
      'cloture' => StatusKind.closed,
      'refusee' => StatusKind.refused,
      _ => StatusKind.pending,
    };

/// Valeurs écrites en base.
const kStatutAccepte = 'en_cours';
const kStatutRefuse = 'refusee';

String statusLabel(StatusKind k) => switch (k) {
      StatusKind.pending => 'En attente',
      StatusKind.inProgress => 'En cours',
      StatusKind.closed => 'Clôturée',
      StatusKind.refused => 'Refusée',
    };

Color statusColor(StatusKind k) => switch (k) {
      StatusKind.pending => kOrange,
      StatusKind.inProgress => const Color(0xFF1E88E5),
      StatusKind.closed => const Color(0xFF2E9E5B),
      StatusKind.refused => kRed,
    };

class StatusChip extends StatelessWidget {
  const StatusChip(this.kind, {super.key, this.label});
  final StatusKind kind;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final c = statusColor(kind);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label ?? statusLabel(kind),
          style:
              TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// Ligne de filtres (chips) réutilisable.
class FilterBar extends StatelessWidget {
  const FilterBar(
      {super.key,
      required this.labels,
      required this.selected,
      required this.onChanged});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => ChoiceChip(
          label: Text(labels[i]),
          selected: selected == i,
          selectedColor: kOrange,
          labelStyle: TextStyle(
              color: selected == i ? Colors.white : Colors.black87,
              fontWeight: FontWeight.w600),
          onSelected: (_) => onChanged(i),
        ),
      ),
    );
  }
}

// ─────────────────────────── Dialogues / messages ────────────────────────────
Future<bool> confirmDialog(BuildContext context,
    {required String title,
    required String message,
    String confirmLabel = 'Confirmer',
    Color color = kRed}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler')),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel, style: TextStyle(color: color))),
      ],
    ),
  );
  return r == true;
}

void showSnack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));

/// Redirection après déconnexion vers l'écran de connexion principal.
void goToLogin(BuildContext context) {
  Navigator.of(context, rootNavigator: true)
      .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
}

// ─────────────────────────── Avatar ──────────────────────────────────────────
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.url, this.name = '', this.radius = 22});
  final String? url;
  final String name;
  final double radius;
  @override
  Widget build(BuildContext context) {
    return ProfileAvatar(
      url: url,
      radius: radius,
      backgroundColor: kOrange.withValues(alpha: 0.15),
      iconColor: kOrange,
    );
  }
}

// ─────────────────────────── Loading / Error / Empty + refresh ───────────────
/// Charge des données async et gère Loading, Error, Empty et RefreshIndicator.
/// Le `builder` doit retourner un widget scrollable avec
/// `AlwaysScrollableScrollPhysics` pour que le pull-to-refresh fonctionne.
class AsyncView<T> extends StatefulWidget {
  const AsyncView({
    super.key,
    required this.load,
    required this.isEmpty,
    required this.builder,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyText = 'Rien à afficher pour le moment',
  });
  final Future<T> Function() load;
  final bool Function(T data) isEmpty;
  final Widget Function(BuildContext, T, Future<void> Function() reload)
      builder;
  final IconData emptyIcon;
  final String emptyText;

  @override
  State<AsyncView<T>> createState() => AsyncViewState<T>();
}

class AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  Future<void> reload() async {
    final f = widget.load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {/* l'erreur est affichée par le FutureBuilder */}
  }

  Widget _centered(Widget child) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [SizedBox(height: 320, child: Center(child: child))],
      );

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: kOrange,
      onRefresh: reload,
      child: FutureBuilder<T>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return _centered(const CircularProgressIndicator(color: kOrange));
          }
          if (snap.hasError) {
            return _centered(Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, size: 48, color: kRed),
                const SizedBox(height: 12),
                Text('Une erreur est survenue.\n${snap.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black54)),
                const SizedBox(height: 12),
                OutlinedButton(
                    onPressed: reload, child: const Text('Réessayer')),
              ]),
            ));
          }
          final data = snap.data as T;
          if (widget.isEmpty(data)) {
            return _centered(Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(widget.emptyIcon, size: 56, color: Colors.black26),
              const SizedBox(height: 12),
              Text(widget.emptyText,
                  style: const TextStyle(color: Colors.black54, fontSize: 15)),
            ]));
          }
          return widget.builder(context, data, reload);
        },
      ),
    );
  }
}

// ─────────────────────────── AppBar + cloche de notifications ────────────────
AppBar artisanAppBar(String title) => AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FixItLogo.appBar(
            widthFactor: 0.14,
            minWidth: 32,
            maxWidth: 44,
            maxHeight: 32,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: Colors.white,
      elevation: 0.5,
      centerTitle: false,
      actions: const [NotificationBell()],
    );

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  final _svc = NotificationService();
  RealtimeChannel? _channel;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
    try {
      _channel = _svc.subscribe((_) => _refresh());
    } catch (_) {/* temps réel indisponible : on ignore */}
  }

  @override
  void dispose() {
    final ch = _channel;
    if (ch != null) _svc.unsubscribe(ch);
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final list = await _svc.fetchUnread();
      if (mounted) setState(() => _unread = list.length);
    } catch (_) {}
  }

  Future<void> _open() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _NotificationsSheet(service: _svc),
    );
    _refresh();
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Notifications',
        onPressed: _open,
        icon: Badge(
          isLabelVisible: _unread > 0,
          label: Text('$_unread'),
          backgroundColor: kRed,
          child: const Icon(Icons.notifications_none, color: Colors.black87),
        ),
      );
}

class _NotificationsSheet extends StatefulWidget {
  const _NotificationsSheet({required this.service});
  final NotificationService service;
  @override
  State<_NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<_NotificationsSheet> {
  List<AppNotification> _notifications = const [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final list = await widget.service.fetchAll();
      if (!mounted) return;
      setState(() {
        _notifications = list;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
          child: Row(children: [
            const Expanded(
                child: Text('Notifications',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            TextButton(
              onPressed: () async {
                try {
                  await widget.service.markAllAsRead();
                  await _reload();
                } catch (e) {
                  if (context.mounted) {
                    showSnack(context, 'Action impossible : $e');
                  }
                }
              },
              child: const Text('Tout marquer comme lu',
                  style: TextStyle(color: kOrange)),
            ),
          ]),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: kOrange))
              : _error != null
                  ? Center(child: Text('Erreur : $_error'))
                  : _notifications.isEmpty
                      ? const Center(child: Text('Aucune notification'))
                      : ListView.separated(
                          itemCount: _notifications.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final n = _notifications[i];
                            return ListTile(
                              leading: Icon(Icons.circle,
                                  size: 10,
                                  color: n.lu ? Colors.transparent : kOrange),
                              title: Text(n.contenu,
                                  style: TextStyle(
                                      fontWeight: n.lu
                                          ? FontWeight.normal
                                          : FontWeight.bold)),
                              subtitle:
                                  Text(fmtDate(n.dateEnvoi.toIso8601String())),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  try {
                                    await widget.service.delete(n.id);
                                    await _reload();
                                  } catch (e) {
                                    if (context.mounted) {
                                      showSnack(context,
                                          'Suppression impossible : $e');
                                    }
                                  }
                                },
                              ),
                              onTap: () async {
                                if (!n.lu) {
                                  try {
                                    await widget.service.markAsRead(n.id);
                                    await _reload();
                                  } catch (_) {}
                                }
                              },
                            );
                          },
                        ),
        ),
      ]),
    );
  }
}
