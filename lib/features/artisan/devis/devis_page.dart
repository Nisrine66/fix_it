import 'package:material_ui/material_ui.dart';

import '../artisan_data.dart';

// ⚠️ La table `devis` n'existe pas encore dans le schéma. Voir la proposition
// supabase/migrations/001_add_devis_table.sql. Tant qu'elle n'est pas créée,
// la page affiche un état d'erreur explicite.
//
// Colonnes : id_devis, date_creation, titre, description, prix,
//            statut (en_attente | accepte | refuse), demande_id,
//            artisan_id, client_id.

const _kDevisPending = 'en_attente';

StatusKind _devisKind(dynamic s) => switch (s?.toString()) {
      'accepte' => StatusKind.closed, // affiché « Accepté »
      'refuse' => StatusKind.refused,
      _ => StatusKind.pending,
    };

String _devisLabel(dynamic s) => switch (s?.toString()) {
      'accepte' => 'Accepté',
      'refuse' => 'Refusé',
      _ => 'En attente',
    };

class _DevisChip extends StatelessWidget {
  const _DevisChip(this.statut);
  final dynamic statut;
  @override
  Widget build(BuildContext context) =>
      StatusChip(_devisKind(statut), label: _devisLabel(statut));
}

/// Gestion des devis de l'artisan : liste, filtres, détail, création, édition.
class DevisPage extends StatefulWidget {
  const DevisPage({super.key});
  @override
  State<DevisPage> createState() => _DevisPageState();
}

class _DevisPageState extends State<DevisPage> {
  static const _labels = ['Tous', 'En attente', 'Acceptés', 'Refusés'];
  static const _values = [null, 'en_attente', 'accepte', 'refuse'];
  int _filter = 0;
  final _key = GlobalKey<AsyncViewState<List<Map<String, dynamic>>>>();

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await db
        .from('devis')
        .select()
        .eq('artisan_id', requireUid())
        .order('date_creation', ascending: false);
    final users = await fetchUsers(rows.map((r) => r['client_id']));
    return [
      for (final r in rows)
        <String, dynamic>{...r, '_client': users[r['client_id']]}
    ];
  }

  List<Map<String, dynamic>> _filtered(List<Map<String, dynamic>> all) {
    final v = _values[_filter];
    return v == null ? all : all.where((d) => d['statut'] == v).toList();
  }

  Future<void> _openForm([Map<String, dynamic>? devis]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => DevisFormPage(devis: devis)),
    );
    if (saved == true) _key.currentState?.reload();
  }

  Future<void> _openDetail(Map<String, dynamic> d) async {
    final edit = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _DevisDetailPage(devis: d)),
    );
    if (edit == true && mounted) await _openForm(d);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: artisanAppBar('Devis'),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kOrange,
        foregroundColor: Colors.white,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Nouveau devis'),
      ),
      body: Column(children: [
        FilterBar(
            labels: _labels,
            selected: _filter,
            onChanged: (i) => setState(() => _filter = i)),
        Expanded(
          child: AsyncView<List<Map<String, dynamic>>>(
            key: _key,
            load: _load,
            isEmpty: (d) => d.isEmpty,
            emptyIcon: Icons.receipt_long_outlined,
            emptyText: 'Aucun devis créé',
            builder: (context, all, _) {
              final list = _filtered(all);
              if (list.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    Center(child: Text('Aucun devis dans cette catégorie')),
                  ],
                );
              }
              return ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                itemCount: list.length,
                itemBuilder: (_, i) => _DevisCard(
                    devis: list[i], onTap: () => _openDetail(list[i])),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _DevisCard extends StatelessWidget {
  const _DevisCard({required this.devis, required this.onTap});
  final Map<String, dynamic> devis;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final client = devis['_client'] as Map<String, dynamic>?;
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
              Expanded(
                  child: Text(devis['titre']?.toString() ?? 'Devis',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold))),
              _DevisChip(devis['statut']),
            ]),
            const SizedBox(height: 6),
            Text(userName(client),
                style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 10),
            Row(children: [
              Text('${devis['prix'] ?? '-'} $kCurrency',
                  style: const TextStyle(
                      color: kOrange,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
              const Spacer(),
              const Icon(Icons.schedule, size: 14, color: Colors.black45),
              const SizedBox(width: 4),
              Text(fmtDate(devis['date_creation']),
                  style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Détail d'un devis. Retourne `true` si l'artisan demande la modification.
class _DevisDetailPage extends StatelessWidget {
  const _DevisDetailPage({required this.devis});
  final Map<String, dynamic> devis;

  @override
  Widget build(BuildContext context) {
    final client = devis['_client'] as Map<String, dynamic>?;
    // Modifiable uniquement tant qu'il est en attente.
    final editable = devis['statut'] == _kDevisPending;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: const Text('Détail du devis',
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
                Expanded(
                    child: Text(devis['titre']?.toString() ?? 'Devis',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold))),
                _DevisChip(devis['statut']),
              ]),
              const SizedBox(height: 8),
              Text('Client : ${userName(client)}'),
              Text('Créé le ${fmtDate(devis['date_creation'])}',
                  style: const TextStyle(color: Colors.black54)),
              const Divider(height: 28),
              Text('${devis['prix'] ?? '-'} $kCurrency',
                  style: const TextStyle(
                      color: kOrange,
                      fontSize: 26,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              const Text('Description',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(devis['description']?.toString() ?? '-'),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        if (editable)
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.edit),
            label: const Text('MODIFIER LE DEVIS'),
            style: ElevatedButton.styleFrom(
                backgroundColor: kOrange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14)),
          )
        else
          const Center(
              child: Text('Ce devis ne peut plus être modifié.',
                  style: TextStyle(color: Colors.black54))),
      ]),
    );
  }
}

/// Formulaire de création / modification. Retourne `true` après enregistrement.
/// Un devis est lié à une demande : le client en est déduit.
class DevisFormPage extends StatefulWidget {
  const DevisFormPage({super.key, this.devis});
  final Map<String, dynamic>? devis;
  @override
  State<DevisFormPage> createState() => _DevisFormPageState();
}

class _DevisFormPageState extends State<DevisFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final _titre =
      TextEditingController(text: widget.devis?['titre']?.toString());
  late final _desc =
      TextEditingController(text: widget.devis?['description']?.toString());
  late final _prix =
      TextEditingController(text: widget.devis?['prix']?.toString());
  int? _demandeId;
  bool _saving = false;
  late final Future<List<Map<String, dynamic>>> _demandes = _loadDemandes();

  bool get _isEdit => widget.devis != null;

  @override
  void initState() {
    super.initState();
    _demandeId = (widget.devis?['demande_id'] as num?)?.toInt();
  }

  @override
  void dispose() {
    _titre.dispose();
    _desc.dispose();
    _prix.dispose();
    super.dispose();
  }

  /// Demandes sur lesquelles un devis peut être émis (hors refusées).
  Future<List<Map<String, dynamic>>> _loadDemandes() async {
    final rows = await db
        .from('demandes')
        .select()
        .eq('artisan_id', requireUid())
        .neq('statut', kStatutRefuse)
        .order('date_demande', ascending: false);
    final users = await fetchUsers(rows.map((r) => r['client_id']));
    return [
      for (final r in rows)
        <String, dynamic>{...r, '_client': users[r['client_id']]}
    ];
  }

  Future<void> _save(List<Map<String, dynamic>> demandes) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final prix = num.parse(_prix.text.trim().replaceAll(',', '.'));
    try {
      if (_isEdit) {
        await db.from('devis').update({
          'titre': _titre.text.trim(),
          'description': _desc.text.trim(),
          'prix': prix,
        }).eq('id_devis', widget.devis!['id_devis']);
      } else {
        final d = demandes.firstWhere((x) => x['id_demande'] == _demandeId);
        await db.from('devis').insert({
          'titre': _titre.text.trim(),
          'description': _desc.text.trim(),
          'prix': prix,
          'statut': _kDevisPending,
          'demande_id': _demandeId,
          'artisan_id': requireUid(),
          'client_id': d['client_id'],
        });
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, 'Enregistrement impossible : $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: Text(_isEdit ? 'Modifier le devis' : 'Nouveau devis',
            style: const TextStyle(color: Colors.black87)),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black87),
        elevation: 0.5,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _demandes,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
                child: CircularProgressIndicator(color: kOrange));
          }
          if (snap.hasError) {
            return Center(child: Text('Erreur : ${snap.error}'));
          }
          final demandes = snap.data ?? [];
          return Form(
            key: _formKey,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              DropdownButtonFormField<int>(
                initialValue:
                    demandes.any((d) => d['id_demande'] == _demandeId)
                        ? _demandeId
                        : null,
                isExpanded: true,
                decoration: _deco('Demande concernée'),
                items: [
                  for (final d in demandes)
                    DropdownMenuItem(
                      value: d['id_demande'] as int,
                      child: Text(
                          '${userName(d['_client'] as Map<String, dynamic>?)} — ${d['description'] ?? ''}',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _isEdit ? null : (v) => setState(() => _demandeId = v),
                validator: (v) => (v == null && _demandeId == null)
                    ? 'Choisissez une demande'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _titre,
                decoration: _deco('Titre du service'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Titre requis' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _desc,
                maxLines: 5,
                decoration: _deco('Description'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Description requise'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _prix,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _deco('Prix ($kCurrency)'),
                validator: (v) {
                  final n = num.tryParse((v ?? '').trim().replaceAll(',', '.'));
                  return (n == null || n <= 0) ? 'Prix invalide' : null;
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _saving ? null : () => _save(demandes),
                style: ElevatedButton.styleFrom(
                    backgroundColor: kOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text(_isEdit ? 'ENREGISTRER' : 'CRÉER LE DEVIS'),
              ),
            ]),
          );
        },
      ),
    );
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
      );
}
