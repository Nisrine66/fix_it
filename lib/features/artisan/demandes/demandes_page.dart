import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../artisan_data.dart';
import '../../../models/demande.dart';
import '../../../services/demande_service.dart';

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
  final _demandeService = DemandeService();
  final Map<int, String> _processingActions = {};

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
        },
    ];
  }

  Future<void> _setStatus(
    int id,
    String value,
    Future<void> Function() reload,
  ) async {
    if (_processingActions.containsKey(id)) return;
    setState(() => _processingActions[id] = value);

    try {
      final demande = await _demandeService.changerStatutParArtisan(
        idDemande: id,
        statut: value,
      );
      String? notificationError;
      try {
        await _demandeService.notifierClientDecision(demande);
      } catch (error) {
        notificationError = _errorMessage(error);
      }

      await reload();
      if (!mounted) return;
      showSnack(
        context,
        notificationError == null
            ? 'Demande ${value == Demande.enCours ? 'acceptée' : 'refusée'}.'
            : 'Statut enregistré, mais notification impossible : '
                  '$notificationError',
      );
    } on PostgrestException catch (error) {
      if (mounted) {
        showSnack(context, 'Échec de la mise à jour : ${error.message}');
      }
    } catch (e) {
      if (mounted) {
        showSnack(context, 'Échec de la mise à jour : ${_errorMessage(e)}');
      }
    } finally {
      if (mounted) {
        setState(() => _processingActions.remove(id));
      }
    }
  }

  String _errorMessage(Object error) => error
      .toString()
      .replaceFirst('Exception: ', '')
      .replaceFirst('Bad state: ', '');

  Future<void> _refuse(
    Map<String, dynamic> d,
    Future<void> Function() reload,
  ) async {
    final ok = await confirmDialog(
      context,
      title: 'Refuser la demande ?',
      message: 'Le client sera informé du refus.',
      confirmLabel: 'Refuser',
    );
    if (ok) {
      await _setStatus((d['id_demande'] as num).toInt(), kStatutRefuse, reload);
    }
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
      body: Column(
        children: [
          FilterBar(
            labels: _labels,
            selected: _filter,
            onChanged: (i) => setState(() => _filter = i),
          ),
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
                      Center(
                        child: Text('Aucune demande dans cette catégorie'),
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final d = list[i];
                    final demandeId = (d['id_demande'] as num).toInt();
                    final pending =
                        demandeKind(d['statut']) == StatusKind.pending;
                    return _DemandeCard(
                      demande: d,
                      processingAction: _processingActions[demandeId],
                      onTap: () async {
                        final changed = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DemandeDetailPage(demande: d),
                          ),
                        );
                        if (changed == true) await reload();
                      },
                      onAccept: pending
                          ? () => _setStatus(demandeId, kStatutAccepte, reload)
                          : null,
                      onRefuse: pending ? () => _refuse(d, reload) : null,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DemandeCard extends StatelessWidget {
  const _DemandeCard({
    required this.demande,
    required this.onTap,
    this.processingAction,
    this.onAccept,
    this.onRefuse,
  });
  final Map<String, dynamic> demande;
  final VoidCallback onTap;
  final String? processingAction;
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  UserAvatar(
                    url: client?['photo_profil'] as String?,
                    name: userName(client),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName(client),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        if (service.isNotEmpty)
                          Text(
                            service,
                            style: const TextStyle(
                              color: kOrange,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  StatusChip(
                    demandeKind(demande['statut']),
                    label:
                        demandeKind(demande['statut']) == StatusKind.inProgress
                        ? 'Acceptée'
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                demande['description']?.toString() ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.event_rounded, size: 14, color: kOrange),
                  const SizedBox(width: 4),
                  Text(
                    demande['date_intervention'] != null
                        ? 'Intervention : ${fmtDate(demande['date_intervention'])}'
                        : 'Créée le ${fmtDate(demande['date_demande'])}',
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (onAccept != null || onRefuse != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: processingAction == null ? onRefuse : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kRed,
                          side: const BorderSide(color: kRed),
                        ),
                        child: processingAction == kStatutRefuse
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Refuser'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: processingAction == null ? onAccept : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kOrange,
                          foregroundColor: Colors.white,
                        ),
                        child: processingAction == kStatutAccepte
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Accepter'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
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
  final _demandeService = DemandeService();

  Future<void> _update(String value, {bool confirm = false}) async {
    if (_busy) return;
    if (confirm) {
      final ok = await confirmDialog(
        context,
        title: 'Refuser la demande ?',
        message: 'Cette action informera le client.',
        confirmLabel: 'Refuser',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    var navigatedBack = false;
    try {
      final updated = await _demandeService.changerStatutParArtisan(
        idDemande: (widget.demande['id_demande'] as num).toInt(),
        statut: value,
      );
      String? notificationError;
      try {
        await _demandeService.notifierClientDecision(updated);
      } catch (error) {
        notificationError = error.toString().replaceFirst('Exception: ', '');
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      navigatedBack = true;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              notificationError == null
                  ? 'Demande ${value == Demande.enCours ? 'acceptée' : 'refusée'}.'
                  : 'Statut enregistré, mais notification impossible : '
                        '$notificationError',
            ),
          ),
        );
    } on PostgrestException catch (error) {
      if (mounted) {
        showSnack(context, 'Échec de la mise à jour : ${error.message}');
      }
    } catch (error) {
      if (mounted) {
        showSnack(
          context,
          'Échec de la mise à jour : '
          '${error.toString().replaceFirst('Bad state: ', '')}',
        );
      }
    } finally {
      if (mounted && !navigatedBack) setState(() => _busy = false);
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
        title: const Text(
          'Détail de la demande',
          style: TextStyle(color: Colors.black87),
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black87),
        elevation: 0.5,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatar(
                        url: client?['photo_profil'] as String?,
                        name: userName(client),
                        radius: 28,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          userName(client),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      StatusChip(
                        kind,
                        label: kind == StatusKind.inProgress
                            ? 'Acceptée'
                            : null,
                      ),
                    ],
                  ),
                  const Divider(height: 28),
                  if (service.isNotEmpty)
                    _row(Icons.build_outlined, 'Service', service),
                  if (d['date_intervention'] != null)
                    _row(
                      Icons.event_rounded,
                      "Date d'intervention",
                      fmtDate(d['date_intervention']),
                    ),
                  _row(
                    Icons.calendar_today_outlined,
                    'Date de demande',
                    fmtDate(d['date_demande']),
                  ),
                  if (client?['ville'] != null)
                    _row(
                      Icons.location_on_outlined,
                      'Ville',
                      client!['ville'].toString(),
                    ),
                  if (client?['telephone'] != null)
                    _row(
                      Icons.phone_outlined,
                      'Téléphone',
                      client!['telephone'].toString(),
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'Description',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(d['description']?.toString() ?? 'Aucune description'),
                ],
              ),
            ),
          ),
          if (kind == StatusKind.pending) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _update(kStatutRefuse, confirm: true),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kRed,
                      side: const BorderSide(color: kRed),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('REFUSER'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _busy ? null : () => _update(kStatutAccepte),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kOrange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('ACCEPTER'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Icon(icon, size: 18, color: kOrange),
        const SizedBox(width: 10),
        Text('$label : ', style: const TextStyle(color: Colors.black54)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
