import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../services/storage_service.dart';

// ─── Palette ────────────────────────────────────────────────────────────────
const Color _kBackground = Color(0xFFF7F8FA);
const Color _kBorder = Color(0xFFEAECEF);
const Color _kPrimary = Color(0xFFF26522);
const Color _kPrimaryLight = Color(0xFFFFF3EC);
const Color _kTextDark = Color(0xFF1F2933);
const Color _kTextGrey = Color(0xFF6B7280);
const Color _kFieldBg = Color(0xFFF3F4F6);
const Color _kRed = Color(0xFFC62828);

// ─── Schéma Supabase (adapte ces noms à ta base) ────────────────────────────
const String _kTable = 'utilisateurs';
const String _kIdColumn = 'id';
const String _colNom = 'nom_complet';
const String _colEmail = 'email';
const String _colTel = 'telephone';
const String _colVille = 'ville';
const String _colCodePostal = 'code_postal';
const String _colCin = 'cin';
const String _colSexe = 'sexe';
const String _colPhoto = 'photo_profile';

/// Page "Mon Profil" du client.
class ProfilePage extends StatefulWidget {
  /// Si `true` (ou si Supabase n'est pas initialisé), charge un profil de test.
  final bool useMockData;

  const ProfilePage({super.key, this.useMockData = false});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _storage = StorageService();
  final _picker = ImagePicker();

  final _nomCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _telCtrl = TextEditingController();
  final _villeCtrl = TextEditingController();
  final _cpCtrl = TextEditingController();
  final _cinCtrl = TextEditingController();
  String? _sexe;

  String? _photoUrl; // URL distante
  Uint8List? _localPhoto; // aperçu local (mode mock)
  String _displayName = '';
  String _displayEmail = '';

  bool _mock = false;
  bool _loading = true;
  bool _editing = false;
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _mock = widget.useMockData;
    _loadProfile();
  }

  @override
  void dispose() {
    for (final c in [_nomCtrl, _emailCtrl, _telCtrl, _villeCtrl, _cpCtrl, _cinCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  // ─── Données ──────────────────────────────────────────────────────────────

  bool get _supabaseReady {
    try {
      Supabase.instance.client;
      return true;
    } catch (_) {
      return false;
    }
  }

  String? get _userId =>
      _mock ? null : Supabase.instance.client.auth.currentUser?.id;

  Future<void> _loadProfile() async {
    setState(() => _loading = true);

    if (_mock || !_supabaseReady) {
      _mock = true;
      _fill({
        _colNom: 'Youssef Alami',
        _colEmail: 'youssef.alami@email.com',
        _colVille: 'Casablanca',
        _colCodePostal: '20000',
        _colTel: '0612345678',
        _colCin: 'BK123456',
        _colSexe: 'Homme',
      });
      setState(() => _loading = false);
      return;
    }

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('Vous devez être connecté.');

      final data = await Supabase.instance.client
          .from(_kTable)
          .select()
          .eq(_kIdColumn, user.id)
          .maybeSingle();

      // Si aucune ligne n'existe encore, on part de l'email d'authentification.
      _fill(data ?? {_colEmail: user.email});
    } on PostgrestException catch (e) {
      _snack('Impossible de charger le profil : ${e.message}', error: true);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Remplit les contrôleurs depuis une Map (ligne Supabase ou mock).
  void _fill(Map<String, dynamic> d) {
    _nomCtrl.text = (d[_colNom] ?? '').toString();
    _emailCtrl.text = (d[_colEmail] ?? '').toString();
    _telCtrl.text = (d[_colTel] ?? '').toString();
    _villeCtrl.text = (d[_colVille] ?? '').toString();
    _cpCtrl.text = (d[_colCodePostal] ?? '').toString();
    _cinCtrl.text = (d[_colCin] ?? '').toString();
    final s = d[_colSexe]?.toString();
    _sexe = (s == 'Homme' || s == 'Femme') ? s : null;
    _photoUrl = d[_colPhoto] as String?;
    _displayName = _nomCtrl.text;
    _displayEmail = _emailCtrl.text;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      if (!_mock) {
        await Supabase.instance.client.from(_kTable).update({
          _colNom: _nomCtrl.text.trim(),
          _colTel: _telCtrl.text.trim(),
          _colVille: _villeCtrl.text.trim(),
          _colCodePostal: _cpCtrl.text.trim(),
          _colCin: _cinCtrl.text.trim(),
          _colSexe: _sexe,
        }).eq(_kIdColumn, _userId!);
      } else {
        await Future.delayed(const Duration(milliseconds: 600));
      }
      if (!mounted) return;
      setState(() {
        _displayName = _nomCtrl.text.trim();
        _editing = false;
      });
      _snack('Profil mis à jour avec succès.');
    } on PostgrestException catch (e) {
      _snack('Échec de la sauvegarde : ${e.message}', error: true);
    } catch (e) {
      _snack('Erreur inattendue lors de la sauvegarde.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancelEdit() {
    // Rétablit les valeurs affichées (annule les modifications non enregistrées).
    _nomCtrl.text = _displayName;
    _formKey.currentState?.reset();
    _loadProfile().then((_) {
      if (mounted) setState(() => _editing = false);
    });
  }

  // ─── Photo de profil ──────────────────────────────────────────────────────

  void _showPhotoSourceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: _kPrimary),
              title: const Text('Galerie'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: _kPrimary),
              title: const Text('Caméra'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (file == null) return; // annulé par l'utilisateur

      setState(() => _uploading = true);
      final bytes = await file.readAsBytes();
      final dotIndex = file.name.lastIndexOf('.');
      final ext = dotIndex == -1 ? 'jpg' : file.name.substring(dotIndex + 1);

      if (_mock) {
        // Mode démo : simple aperçu local.
        await Future.delayed(const Duration(milliseconds: 500));
        if (!mounted) return;
        setState(() => _localPhoto = bytes);
      } else {
        final userId = _userId;
        if (userId == null) throw Exception('Vous devez être connecté.');

        // Supprime l'ancienne photo si l'extension change (ex. png → jpg).
        final oldPath =
        _photoUrl == null ? null : StorageService.pathFromPublicUrl(_photoUrl!);
        final newPath = '$userId/avatar.${ext.toLowerCase()}';
        if (oldPath != null && oldPath != newPath) {
          try {
            await _storage.deleteProfileImage(oldPath);
          } catch (_) {/* non bloquant */}
        }

        final url = await _storage.uploadProfileImage(
          userId: userId,
          fileBytes: bytes,
          fileExtension: ext,
        );
        await Supabase.instance.client
            .from(_kTable)
            .update({_colPhoto: url}).eq(_kIdColumn, userId);

        if (!mounted) return;
        setState(() {
          _photoUrl = url;
          _localPhoto = null;
        });
      }
      _snack('Photo de profil mise à jour.');
    } on PostgrestException catch (e) {
      _snack('Photo envoyée mais profil non mis à jour : ${e.message}', error: true);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // ─── Actions du compte ────────────────────────────────────────────────────

  Future<void> _signOut() async {
    if (_mock) {
      _snack('Déconnexion simulée (mode démo).');
      return;
    }
    try {
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;
      // La redirection vers l'écran de connexion se fait idéalement via
      // un listener onAuthStateChange ; ici on revient à la racine.
      Navigator.of(context).popUntil((r) => r.isFirst);
    } on AuthException catch (e) {
      _snack('Déconnexion impossible : ${e.message}', error: true);
    } catch (e) {
      _snack('Erreur inattendue lors de la déconnexion.', error: true);
    }
  }

  Future<void> _deleteProfile() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Supprimer mon profil ?',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
            'Cette action est définitive. Toutes vos informations seront supprimées et ne pourront pas être récupérées.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: _kTextGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer',
                style: TextStyle(color: _kRed, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      if (_mock) {
        await Future.delayed(const Duration(milliseconds: 500));
        if (!mounted) return;
        _snack('Suppression simulée (mode démo).');
        return;
      }

      final userId = _userId;
      if (userId == null) throw Exception('Vous devez être connecté.');

      // 1) Supprime la photo (non bloquant).
      final path =
      _photoUrl == null ? null : StorageService.pathFromPublicUrl(_photoUrl!);
      if (path != null) {
        try {
          await _storage.deleteProfileImage(path);
        } catch (_) {}
      }

      // 2) Supprime la ligne du profil.
      await Supabase.instance.client
          .from(_kTable)
          .delete()
          .eq(_kIdColumn, userId);

      // 3) Déconnecte l'utilisateur.
      // NB : supprimer l'utilisateur dans Supabase Auth nécessite une
      // Edge Function / RPC avec la clé service_role (jamais côté client).
      await Supabase.instance.client.auth.signOut();

      if (!mounted) return;
      _snack('Votre profil a été supprimé.');
      Navigator.of(context).popUntil((r) => r.isFirst);
    } on PostgrestException catch (e) {
      _snack('Suppression impossible : ${e.message}', error: true);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.red.shade600 : Colors.green.shade600,
      ));
  }

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Text('Mon Profil',
            style: TextStyle(
                color: _kTextDark, fontWeight: FontWeight.bold, fontSize: 18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kBorder),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _kPrimary))
          : SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _buildHeaderCard(),
              const SizedBox(height: 16),
              _buildInfoCard(),
              const SizedBox(height: 16),
              _buildActionsCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _kBorder),
    ),
    child: child,
  );

  String get _initials {
    final parts =
    _displayName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }

  // Carte 1 — Avatar + nom + email + badge
  Widget _buildHeaderCard() {
    ImageProvider? image;
    if (_localPhoto != null) {
      image = MemoryImage(_localPhoto!);
    } else if (_photoUrl != null && _photoUrl!.isNotEmpty) {
      image = NetworkImage(_photoUrl!);
    }

    return _card(
      child: Column(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: _kPrimaryLight,
                backgroundImage: image,
                child: image == null
                    ? Text(_initials,
                    style: const TextStyle(
                        color: _kPrimary,
                        fontSize: 30,
                        fontWeight: FontWeight.bold))
                    : null,
              ),
              // Loader pendant l'envoi
              if (_uploading)
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                        color: Colors.black38, shape: BoxShape.circle),
                    child: const Center(
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 3),
                    ),
                  ),
                ),
              // Bouton caméra
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  onTap: _uploading ? null : _showPhotoSourceSheet,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _kPrimary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Icons.photo_camera,
                        size: 16, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(_displayName.isEmpty ? 'Utilisateur' : _displayName,
              style: const TextStyle(
                  fontSize: 19, fontWeight: FontWeight.bold, color: _kTextDark)),
          const SizedBox(height: 2),
          Text(_displayEmail,
              style: const TextStyle(color: _kTextGrey, fontSize: 14)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
                color: _kPrimaryLight, borderRadius: BorderRadius.circular(20)),
            child: const Text('Client',
                style: TextStyle(
                    color: _kPrimary, fontWeight: FontWeight.bold, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  /// Décoration commune des champs (fond gris clair, bords arrondis 12).
  InputDecoration _fieldDecoration(String label, {IconData? icon}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    );
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _kTextGrey),
      prefixIcon: icon == null ? null : Icon(icon, size: 20, color: _kTextGrey),
      filled: true,
      fillColor: _kFieldBg,
      border: border,
      enabledBorder: border,
      disabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kPrimary, width: 1.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kRed, width: 1.2),
      ),
    );
  }

  static const TextStyle _fieldStyle = TextStyle(color: _kTextDark, fontSize: 15);

  // Carte 2 — Formulaire
  Widget _buildInfoCard() {
    return _card(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Informations personnelles',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _kTextDark)),
                ),
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => _editing
                      ? _cancelEdit()
                      : setState(() => _editing = true),
                  style: TextButton.styleFrom(foregroundColor: _kPrimary),
                  child: Text(_editing ? 'Annuler' : 'Modifier',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Nom complet (requis)
            TextFormField(
              controller: _nomCtrl,
              enabled: _editing,
              style: _fieldStyle,
              textCapitalization: TextCapitalization.words,
              decoration: _fieldDecoration('Nom complet', icon: Icons.person_outline),
              validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Le nom complet est requis' : null,
            ),
            const SizedBox(height: 12),

            // Email (toujours lecture seule)
            TextFormField(
              controller: _emailCtrl,
              enabled: false,
              style: const TextStyle(color: _kTextGrey, fontSize: 15),
              decoration: _fieldDecoration('Email', icon: Icons.mail_outline),
            ),
            const SizedBox(height: 12),

            // Téléphone
            TextFormField(
              controller: _telCtrl,
              enabled: _editing,
              style: _fieldStyle,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              decoration: _fieldDecoration('Téléphone', icon: Icons.phone_outlined)
                  .copyWith(counterText: ''),
              validator: (v) {
                if (v == null || v.isEmpty) return null; // optionnel
                return RegExp(r'^\d{10}$').hasMatch(v)
                    ? null
                    : 'Le numéro doit contenir 10 chiffres';
              },
            ),
            const SizedBox(height: 12),

            // Ville
            TextFormField(
              controller: _villeCtrl,
              enabled: _editing,
              style: _fieldStyle,
              textCapitalization: TextCapitalization.words,
              decoration:
              _fieldDecoration('Ville', icon: Icons.location_city_outlined),
            ),
            const SizedBox(height: 12),

            // Code postal
            TextFormField(
              controller: _cpCtrl,
              enabled: _editing,
              style: _fieldStyle,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 5,
              decoration: _fieldDecoration('Code postal',
                  icon: Icons.markunread_mailbox_outlined)
                  .copyWith(counterText: ''),
              validator: (v) {
                if (v == null || v.isEmpty) return null;
                return v.length == 5 ? null : 'Le code postal doit contenir 5 chiffres';
              },
            ),
            const SizedBox(height: 12),

            // CIN
            TextFormField(
              controller: _cinCtrl,
              enabled: _editing,
              style: _fieldStyle,
              textCapitalization: TextCapitalization.characters,
              decoration: _fieldDecoration('CIN', icon: Icons.badge_outlined),
            ),
            const SizedBox(height: 12),

            // Sexe
            DropdownButtonFormField<String>(
              value: _sexe,
              style: _fieldStyle,
              decoration: _fieldDecoration('Sexe', icon: Icons.wc_outlined),
              items: const ['Homme', 'Femme']
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: _editing ? (v) => setState(() => _sexe = v) : null,
            ),

            // Bouton enregistrer (mode édition uniquement)
            if (_editing) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kPrimary,
                    disabledBackgroundColor: _kPrimary.withOpacity(0.7),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _saving
                      ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white),
                  )
                      : const Text('Enregistrer les modifications',
                      style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Carte 3 — Actions du compte
  Widget _buildActionsCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.logout, color: _kTextDark),
            title: const Text('Se déconnecter',
                style: TextStyle(fontWeight: FontWeight.w600, color: _kTextDark)),
            trailing: const Icon(Icons.chevron_right, color: _kTextGrey),
            onTap: _signOut,
          ),
          const Divider(height: 1, color: _kBorder),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: _kRed),
            title: const Text('Supprimer mon profil',
                style: TextStyle(fontWeight: FontWeight.w600, color: _kRed)),
            onTap: _deleteProfile,
          ),
        ],
      ),
    );
  }
}