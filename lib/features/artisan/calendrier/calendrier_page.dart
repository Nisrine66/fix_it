import 'package:material_ui/material_ui.dart';

import '../artisan_data.dart';

typedef _Agenda = Map<DateTime, List<Map<String, dynamic>>>;

/// Calendrier mensuel (sans dépendance externe) + interventions du jour.
///
/// ⚠️ Le schéma ne contient pas de table de rendez-vous ni de date
/// d'intervention. Le calendrier affiche donc les demandes acceptées
/// (`en_cours`) et clôturées (`cloture`) à leur `date_demande`.
/// Si une table `rendez_vous` est ajoutée plus tard, seule `_load` change.
class CalendrierPage extends StatefulWidget {
  const CalendrierPage({super.key});
  @override
  State<CalendrierPage> createState() => _CalendrierPageState();
}

class _CalendrierPageState extends State<CalendrierPage> {
  static const _months = [
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet',
    'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
  ];
  static const _weekdays = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = _day(DateTime.now());

  Future<_Agenda> _load() async {
    final rows = await db
        .from('demandes')
        .select()
        .eq('artisan_id', requireUid())
        .inFilter('statut', ['en_cours', 'cloture']).order('date_demande');
    final users = await fetchUsers(rows.map((r) => r['client_id']));
    final metiers = (await fetchMyMetiers()).join(', ');
    final map = <DateTime, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      final d = parseDate(r['date_intervention'] ?? r['date_demande']);
      if (d == null) continue;
      map.putIfAbsent(_day(d), () => []).add(<String, dynamic>{
        ...r,
        '_client': users[r['client_id']],
        '_service': metiers,
      });
    }
    return map;
  }

  void _shiftMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: artisanAppBar('Calendar'),
      body: AsyncView<_Agenda>(
        load: _load,
        isEmpty: (_) => false, // on affiche toujours le calendrier
        builder: (context, agenda, _) {
          final todays = agenda[_selected] ?? [];
          final today = _day(DateTime.now());
          final upcoming = <MapEntry<DateTime, Map<String, dynamic>>>[];
          for (final entry in agenda.entries) {
            if (!entry.key.isBefore(today)) {
              for (final r in entry.value) {
                if (r['statut'] == 'en_cours') {
                  upcoming.add(MapEntry(entry.key, r));
                }
              }
            }
          }
          upcoming.sort((a, b) => a.key.compareTo(b.key));

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (upcoming.isNotEmpty) ...[
                _buildRemindersBanner(upcoming, today),
                const SizedBox(height: 14),
              ],
              _buildCalendar(agenda),
              const SizedBox(height: 16),
              Text(
                'Rendez-vous du ${_selected.day} ${_months[_selected.month - 1].toLowerCase()}',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (todays.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Column(children: [
                    Icon(Icons.event_available,
                        size: 48, color: Colors.black26),
                    SizedBox(height: 8),
                    Text('Aucun rendez-vous prévu ce jour',
                        style: TextStyle(color: Colors.black54)),
                  ]),
                )
              else
                for (final r in todays) _AppointmentCard(rdv: r),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRemindersBanner(
    List<MapEntry<DateTime, Map<String, dynamic>>> upcoming,
    DateTime today,
  ) {
    final preview = upcoming.take(3).toList();
    return Card(
      elevation: 0,
      color: kOrange.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: kOrange.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.notifications_active_rounded,
                    color: kOrange, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Rappels : ${upcoming.length} intervention(s) à venir',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in preview) ...[
              Builder(
                builder: (context) {
                  final diff = item.key.difference(today).inDays;
                  final when = diff == 0
                      ? "Aujourd'hui"
                      : (diff == 1 ? 'Demain' : 'Dans $diff jours');
                  final client = item.value['_client'] as Map<String, dynamic>?;
                  final clientNom = userName(client);
                  final service = (item.value['_service'] ?? '').toString();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: InkWell(
                      onTap: () => setState(() {
                        _selected = item.key;
                        _month = DateTime(item.key.year, item.key.month);
                      }),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: kOrange,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              when,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              service.isNotEmpty
                                  ? '$clientNom • $service'
                                  : clientNom,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${item.key.day.toString().padLeft(2, '0')}/${item.key.month.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar(_Agenda agenda) {
    final lead = _month.weekday - 1; // lundi = 0
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final total = ((lead + days) / 7).ceil() * 7;
    final today = _day(DateTime.now());

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            IconButton(
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: Text('${_months[_month.month - 1]} ${_month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            IconButton(
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right)),
          ]),
          Row(children: [
            for (final w in _weekdays)
              Expanded(
                  child: Center(
                      child: Text(w,
                          style: const TextStyle(
                              color: Colors.black45,
                              fontWeight: FontWeight.w600)))),
          ]),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < total; i++)
                if (i < lead || i >= lead + days)
                  const SizedBox.shrink()
                else
                  _dayCell(DateTime(_month.year, _month.month, i - lead + 1),
                      agenda, today),
            ],
          ),
        ]),
      ),
    );
  }

  Widget _dayCell(DateTime date, _Agenda agenda, DateTime today) {
    final selected = date == _selected;
    final isToday = date == today;
    final has = agenda.containsKey(date);
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: () => setState(() => _selected = date),
      child: Container(
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? kOrange : null,
          border: isToday && !selected ? Border.all(color: kOrange) : null,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${date.day}',
              style: TextStyle(
                  color: selected ? Colors.white : Colors.black87,
                  fontWeight: isToday ? FontWeight.bold : FontWeight.normal)),
          const SizedBox(height: 2),
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  has ? (selected ? Colors.white : kRed) : Colors.transparent,
            ),
          ),
        ]),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.rdv});
  final Map<String, dynamic> rdv;
  @override
  Widget build(BuildContext context) {
    final client = rdv['_client'] as Map<String, dynamic>?;
    final service = (rdv['_service'] ?? '').toString();
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
              color: kOrange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10)),
          child: Text(fmtTime(rdv['date_demande']),
              style:
                  const TextStyle(color: kOrange, fontWeight: FontWeight.bold)),
        ),
        title: Text(userName(client),
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(service.isNotEmpty
            ? service
            : (rdv['description']?.toString() ?? 'Prestation')),
        trailing: StatusChip(demandeKind(rdv['statut'])),
      ),
    );
  }
}
