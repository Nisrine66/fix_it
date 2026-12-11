import 'package:material_ui/material_ui.dart';

import '../artisan_data.dart';

/// Demandes reçues par l'artisan : liste, filtres, accepter / refuser, détail.
///
/// Statuts (enum `demande_statut`) : en_attente, en_cours (acceptée),
/// cloture, refusee. « Accepter » écrit `en_cours`.
class DemandesPage extends StatefulWidget {
  const DemandesPage({super.key});
  @override
  State<DemandesPage> createState() => _DemandesPageState();
}

class _DemandesPageState extends State<DemandesPage> {
  static const _labels = ['Toutes', 'En attente', 'Acceptées', 'Refusées'];
  int _filter = 0;

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await db
        .from('demandes')
        .select()
        .eq('artisan_id', requireUid())
        .order('date_demande', ascending: false);
    final users = await fetchUsers(rows.map((r) => r['client_id']));
    final metiers = (await fetchMyMetiers()).join(', ');
    return [
      for (final r in rows)
        <String, dynamic>{
          ...r,
          '_client': users[r['client_id']],
          '_service': metiers,
        }
    ];
  }

  Future<void> _setStatus(
      int id, String value, Future<void> Function() reload) async {
    try {
      await db.from('demandes').update({'statut': value}).eq('id_demande', id);
      if (mounted) showSnack(context, 'Demande mise à jour');
      await reload();
    } catch (e) {
      if (mounted) showSnack(context, 'Échec de la mise à jour : $e');
    }
  }

  Future<void> _refuse(
      Map<String, dynamic> d, Future<void> Function() reload) async {
    final ok = await confirmDialog(context,
        title: 'Refuser la demande ?',
        message: 'Le client sera informé du refus.',
        confirmLabel: 'Refuser');
    if (ok) await _setStatus(d['id_demande'] as int, kStatutRefuse, reload);
  }

  List<Map<String, dynamic>> _filtered(List<Map<String, dynamic>> all) {
    bool keep(StatusKind k) => switch (_filter) {
          1 => k == StatusKind.pending,
          2 => k == StatusKind.inProgress || k == StatusKind.closed,
          3 => k == StatusKind.refused,
          _ => true,
        };
    return all.where((d) => keep(demandeKind(d['statut']))).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: artisanAppBar('Demandes'),
      body: Column(children: [
        FilterBar(
            labels: _labels,
            selected: _filter,
            onChanged: (i) => setState(() => _filter = i)),
        Expanded(
          child: AsyncView<List<Map<String, dynamic>>>(
            load: _load,
            isEmpty: (d) => d.isEmpty,
            emptyIcon: Icons.assignment_outlined,
            emptyText: 'Aucune demande reçue',
            builder: (context, all, reload) {
              final list = _filtered(all);
              if (list.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    Center(child: Text('Aucune demande dans cette catégorie')),
                  ],
                );
              }
              return ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final d = list[i];
                  final pending =
                      demandeKind(d['statut']) == StatusKind.pending;
                  return _DemandeCard(
                    demande: d,
                    onTap: () async {
                      final changed = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                            builder: (_) => DemandeDetailPage(demande: d)),
                      );
                      if (changed == true) await reload();
                    },
                    onAccept: pending
                        ? () => _setStatus(
                            d['id_demande'] as int, kStatutAccepte, reload)
                        : null,
                    onRefuse: pending ? () => _refuse(d, reload) : null,
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _DemandeCard extends StatelessWidget {
  const _DemandeCard(
      {required this.demande,
      required this.onTap,
      this.onAccept,
      this.onRefuse});
  final Map<String, dynamic> demande;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onRefuse;

  @override
  Widget build(BuildContext context) {
    final client = demande['_client'] as Map<String, dynamic>?;
    final service = (demande['_service'] ?? '').toString();
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              UserAvatar(
                  url: client?['photo_profil'] as String?,
                  name: userName(client)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(userName(client),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      if (service.isNotEmpty)
                        Text(service,
                            style: const TextStyle(
                                color: kOrange, fontWeight: FontWeight.w600)),
                    ]),
              ),
              StatusChip(demandeKind(demande['statut'])),
            ]),
            const SizedBox(height: 10),
            Text(demande['description']?.toString() ?? '',
                maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.schedule, size: 14, color: Colors.black45),
              const SizedBox(width: 4),
              Text(fmtDate(demande['date_demande']),
                  style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ]),
            if (onAccept != null || onRefuse != null) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onRefuse,
                    style: OutlinedButton.styleFrom(
                        foregroundColor: kRed,
                        side: const BorderSide(color: kRed)),
                    child: const Text('Refuser'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onAccept,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: kOrange,
                        foregroundColor: Colors.white),
                    child: const Text('Accepter'),
                  ),
                ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Écran détaillé d'une demande. Retourne `true` si le statut a changé.
class DemandeDetailPage extends StatefulWidget {
  const DemandeDetailPage({super.key, required this.demande});
  final Map<String, dynamic> demande;
  @override
  State<DemandeDetailPage> createState() => _DemandeDetailPageState();
}

class _DemandeDetailPageState extends State<DemandeDetailPage> {
  bool _busy = false;

  Future<void> _update(String value, {bool confirm = false}) async {
    if (confirm) {
      final ok = await confirmDialog(context,
          title: 'Refuser la demande ?',
          message: 'Cette action informera le client.',
          confirmLabel: 'Refuser');
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await db
          .from('demandes')
          .update({'statut': value}).eq('id_demande', widget.demande['id_demande']);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, 'Échec de la mise à jour : $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.demande;
    final client = d['_client'] as Map<String, dynamic>?;
    final kind = demandeKind(d['statut']);
    final service = (d['_service'] ?? '').toString();
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: const Text('Détail de la demande',
            style: TextStyle(color: Colors.black87)),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black87),
        elevation: 0.5,
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                UserAvatar(
                    url: client?['photo_profil'] as String?,
                    name: userName(client),
                    radius: 28),
                const SizedBox(width: 14),
                Expanded(
                    child: Text(userName(client),
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold))),
                StatusChip(kind),
              ]),
              const Divider(height: 28),
              if (service.isNotEmpty)
                _row(Icons.build_outlined, 'Service', service),
              _row(Icons.calendar_today_outlined, 'Date',
                  fmtDate(d['date_demande'])),
              if (client?['ville'] != null)
                _row(Icons.location_on_outlined, 'Ville',
                    client!['ville'].toString()),
              if (client?['telephone'] != null)
                _row(Icons.phone_outlined, 'Téléphone',
                    client!['telephone'].toString()),
              const SizedBox(height: 8),
              const Text('Description',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(d['description']?.toString() ?? 'Aucune description'),
            ]),
          ),
        ),
        if (kind == StatusKind.pending) ...[
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed:
                    _busy ? null : () => _update(kStatutRefuse, confirm: true),
                style: OutlinedButton.styleFrom(
                    foregroundColor: kRed,
                    side: const BorderSide(color: kRed),
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('REFUSER'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _busy ? null : () => _update(kStatutAccepte),
                style: ElevatedButton.styleFrom(
                    backgroundColor: kOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('ACCEPTER'),
              ),
            ),
          ]),
        ],
      ]),
    );
  }

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Icon(icon, size: 18, color: kOrange),
          const SizedBox(width: 10),
          Text('$label : ', style: const TextStyle(color: Colors.black54)),
          Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}
