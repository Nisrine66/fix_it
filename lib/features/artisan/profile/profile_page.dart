import 'package:image_picker/image_picker.dart'; // à ajouter dans pubspec.yaml
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../artisan_data.dart';

/// Profil de l'artisan : My Profile, Professional Info, About Me, Actions.
///
/// Données : `utilisateurs` (nom, ville, telephone, photo_profil),
/// `artisans` (description, localisation, disponibilite) et les métiers via
/// `artisan_metiers` → `metiers`.
/// Le schéma n'a PAS de prénom, de code postal (il est dans `clients`) ni
/// d'expérience pour un artisan : ces champs ne sont donc pas affichés.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _key = GlobalKey<AsyncViewState<Map<String, dynamic>>>();

  Future<Map<String, dynamic>> _load() async {
    final uid = requireUid();
    final user = await db
        .from('utilisateurs')
        .select('id, nom, ville, telephone, photo_profil')
        .eq('id', uid)
        .maybeSingle();
    final artisan =
        await db.from('artisans').select().eq('id', uid).maybeSingle();
    final metiers = await fetchMyMetiers();
    return {
      ...?user,
      'description': artisan?['description'],
      'localisation': artisan?['localisation'],
      'disponibilite': artisan?['disponibilite'],
      '_metiers': metiers,
    };
  }

  Future<void> _edit(Map<String, dynamic> profile) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => EditProfilePage(profile: profile)),
    );
    if (saved == true) _key.currentState?.reload();
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(context,
        title: 'Se déconnecter ?',
        message: 'Vous devrez vous reconnecter pour accéder à votre espace.',
        confirmLabel: 'Se déconnecter',
        color: kOrange);
    if (!ok) return;
    try {
      await db.auth.signOut();
      if (mounted) goToLogin(context);
    } catch (e) {
      if (mounted) showSnack(context, 'Déconnexion impossible : $e');
    }
  }

  Future<void> _deleteAccount() async {
    final ok = await confirmDialog(context,
        title: 'Supprimer le compte ?',
        message:
            'Cette action est définitive : votre profil et vos données seront supprimés.',
        confirmLabel: 'Supprimer');
    if (!ok) return;
    try {
      // Nécessite la fonction SQL de supabase/migrations/002_delete_my_account.sql
      await db.rpc(kDeleteAccountRpc);
      await db.auth.signOut();
      if (mounted) goToLogin(context);
    } catch (e) {
      if (mounted) {
        showSnack(context,
            'Suppression impossible : $e\n(la fonction « $kDeleteAccountRpc » doit exister dans Supabase)');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: artisanAppBar('My Profile'),
      body: AsyncView<Map<String, dynamic>>(
        key: _key,
        load: _load,
        isEmpty: (_) => false,
        builder: (context, p, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            _header(p),
            const SizedBox(height: 20),
            _sectionTitle('Professional Info'),
            _infoCard(p),
            const SizedBox(height: 20),
            _sectionTitle('About Me'),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    (p['description']?.toString().trim().isNotEmpty ?? false)
                        ? p['description'].toString()
                        : 'Aucune description renseignée.',
                    style: const TextStyle(height: 1.4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => _edit(p),
              style: ElevatedButton.styleFrom(
                  backgroundColor: kOrange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('CHANGE INFO'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _logout,
              style: OutlinedButton.styleFrom(
                  foregroundColor: kOrange,
                  side: const BorderSide(color: kOrange),
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('Se déconnecter'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _deleteAccount,
              style: ElevatedButton.styleFrom(
                  backgroundColor: kRed,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              child: const Text('SUPPRIMER LE COMPTE'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _header(Map<String, dynamic> p) {
    final metiers = (p['_metiers'] as List).cast<String>();
    return Column(children: [
      UserAvatar(
          url: p['photo_profil'] as String?,
          name: userName(p, fallback: 'A'),
          radius: 52),
      const SizedBox(height: 12),
      Text(userName(p, fallback: 'Artisan'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      const SizedBox(height: 2),
      Text(metiers.isEmpty ? 'Métier non renseigné' : metiers.join(' • '),
          style: const TextStyle(color: kOrange, fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );

  Widget _infoCard(Map<String, dynamic> p) {
    final dispo = p['disponibilite'];
    final rows = <(IconData, String, String)>[
      (Icons.badge_outlined, 'Nom', p['nom']?.toString() ?? '-'),
      (Icons.location_city, 'Ville', p['ville']?.toString() ?? '-'),
      (Icons.place_outlined, 'Localisation',
          p['localisation']?.toString() ?? '-'),
      (Icons.phone_outlined, 'Téléphone', p['telephone']?.toString() ?? '-'),
      (Icons.event_available_outlined, 'Disponibilité',
          dispo == null ? '-' : (dispo == true ? 'Disponible' : 'Indisponible')),
    ];
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          ListTile(
            leading: Icon(rows[i].$1, color: kOrange),
            title: Text(rows[i].$2,
                style: const TextStyle(color: Colors.black54, fontSize: 13)),
            subtitle: Text(rows[i].$3,
                style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
          ),
          if (i < rows.length - 1) const Divider(height: 1, indent: 56),
        ],
      ]),
    );
  }
}

/// Formulaire de modification du profil. Retourne `true` si enregistré.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.profile});
  final Map<String, dynamic> profile;
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c = {
    for (final k in const [
      'nom', 'ville', 'telephone', 'localisation', 'description'
    ])
      k: TextEditingController(text: widget.profile[k]?.toString() ?? '')
  };
  late String? _photoUrl = widget.profile['photo_profil'] as String?;
  late bool _dispo = widget.profile['disponibilite'] != false;
  bool _saving = false;
  bool _uploading = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 800, imageQuality: 80);
      if (x == null) return;
      setState(() => _uploading = true);
      final bytes = await x.readAsBytes();
      final path = '${requireUid()}.jpg';
      final storage = db.storage.from(kAvatarBucket);
      await storage.uploadBinary(path, bytes,
          fileOptions:
              const FileOptions(upsert: true, contentType: 'image/jpeg'));
      // Paramètre de version pour contourner le cache de l'ancienne image.
      final url =
          '${storage.getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
      setState(() => _photoUrl = url);
    } catch (e) {
      if (mounted) showSnack(context, 'Upload de la photo impossible : $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String? _nullIfEmpty(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final uid = requireUid();
      await db.from('utilisateurs').update({
        'nom': _c['nom']!.text.trim(),
        'ville': _nullIfEmpty(_c['ville']!.text),
        'telephone': _nullIfEmpty(_c['telephone']!.text),
        'photo_profil': _photoUrl,
      }).eq('id', uid);
      await db.from('artisans').update({
        'description': _nullIfEmpty(_c['description']!.text),
        'localisation': _nullIfEmpty(_c['localisation']!.text),
        'disponibilite': _dispo,
      }).eq('id', uid);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, 'Enregistrement impossible : $e');
      }
    }
  }

  Widget _field(String key, String label,
      {int lines = 1, bool required = false, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: _c[key],
        maxLines: lines,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none),
        ),
        validator: required
            ? (v) => (v == null || v.trim().isEmpty) ? 'Champ requis' : null
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: const Text('Modifier mes informations',
            style: TextStyle(color: Colors.black87)),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black87),
        elevation: 0.5,
      ),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: Stack(children: [
              UserAvatar(
                  url: _photoUrl,
                  name: _c['nom']!.text.isEmpty ? 'A' : _c['nom']!.text,
                  radius: 54),
              Positioned(
                right: 0,
                bottom: 0,
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: kOrange,
                  child: _uploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.camera_alt,
                              color: Colors.white, size: 18),
                          onPressed: _pickPhoto,
                        ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          _field('nom', 'Nom complet', required: true),
          _field('ville', 'Ville'),
          _field('localisation', 'Localisation'),
          _field('telephone', 'Téléphone', type: TextInputType.phone),
          _field('description', 'À propos de moi', lines: 5),
          SwitchListTile(
            value: _dispo,
            activeThumbColor: kOrange,
            title: const Text('Disponible pour de nouvelles demandes'),
            onChanged: (v) => setState(() => _dispo = v),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: (_saving || _uploading) ? null : _save,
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
                : const Text('ENREGISTRER'),
          ),
        ]),
      ),
    );
  }
}
