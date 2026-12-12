import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validators.dart';
import '../../../services/storage_service.dart';
import '../../../services/supabase_service.dart';
import '../devis/devis_page.dart';
import '../evaluations/evaluation_page.dart';
import '../messages/messages_page.dart';

const Color _kSuccess = Color(0xFF1E8E5A);

/// Page "Mon Profil" du client, liée aux tables `utilisateurs` et `clients`
/// ainsi qu'à Supabase Storage (`avatars`).
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.storageService});

  final StorageService? storageService;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final StorageService _storage = widget.storageService ?? StorageService();

  final _nomCtrl = TextEditingController();
  final _prenomCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _telCtrl = TextEditingController();
  final _villeCtrl = TextEditingController();
  final _cpCtrl = TextEditingController();
  final _cinCtrl = TextEditingController();

  String? _sexe;
  String? _photoUrl;
  String _displayName = '';
  String _displayEmail = '';

  bool _hasPrenomColumn = false;
  bool _loading = true;
  bool _unauthenticated = false;
  String? _error;
  bool _editing = false;
  bool _saving = false;
  bool _uploading = false;

  int _demandesCount = 0;
  int _devisCount = 0;
  int _evaluationsCount = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    for (final c in [
      _nomCtrl,
      _prenomCtrl,
      _emailCtrl,
      _telCtrl,
      _villeCtrl,
      _cpCtrl,
      _cinCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
      _unauthenticated = false;
    });

    final client = SupabaseService.isInitialized ? SupabaseService.client : null;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      if (!mounted) return;
      setState(() {
        _unauthenticated = true;
        _loading = false;
      });
      return;
    }

    try {
      final results = await Future.wait<dynamic>([
        client.from('utilisateurs').select().eq('id', user.id).maybeSingle(),
        client
            .from('clients')
            .select('id, code_postal')
            .eq('id', user.id)
            .maybeSingle(),
        client.from('demandes').select('id_demande').eq('client_id', user.id),
        client.from('evaluations').select('id_evaluation').eq('client_id', user.id),
        _safeDevisCount(client, user.id),
      ]);

      final userRow = results[0] as Map<String, dynamic>?;
      final clientRow = results[1] as Map<String, dynamic>?;
      final demandesRows = results[2] as List<dynamic>;
      final evalRows = results[3] as List<dynamic>;
      final devisCount = results[4] as int;

      _fill(
        userData: userRow ?? const <String, dynamic>{},
        clientData: clientRow ?? const <String, dynamic>{},
        email: user.email ?? '',
      );

      if (!mounted) return;
      setState(() {
        _demandesCount = demandesRows.length;
        _evaluationsCount = evalRows.length;
        _devisCount = devisCount;
        _loading = false;
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger le profil : ${e.message}';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Erreur inattendue lors du chargement du profil.';
        _loading = false;
      });
    }
  }

  Future<int> _safeDevisCount(SupabaseClient client, String userId) async {
    try {
      final rows = await client
          .from('devis')
          .select('id_devis')
          .eq('client_id', userId);
      return (rows as List).length;
    } catch (_) {
      return 0;
    }
  }

  void _fill({
    required Map<String, dynamic> userData,
    required Map<String, dynamic> clientData,
    required String email,
  }) {
    _hasPrenomColumn = userData.containsKey('prenom');
    _nomCtrl.text = (userData['nom'] ?? '').toString();
    _prenomCtrl.text = (userData['prenom'] ?? '').toString();
    _emailCtrl.text = email;
    _telCtrl.text = (userData['telephone'] ?? '').toString();
    _villeCtrl.text = (userData['ville'] ?? '').toString();
    _cpCtrl.text = (clientData['code_postal'] ?? '').toString();
    _cinCtrl.text = (userData['cin'] ?? '').toString();

    final s = userData['sexe']?.toString();
    _sexe = (s == AppConstants.genderMale || s == AppConstants.genderFemale)
        ? s
        : null;

    final photo = (userData['photo_profil'] as String?)?.trim();
    _photoUrl = (photo == null || photo.isEmpty) ? null : photo;

    _displayName = [
      if (_hasPrenomColumn) _prenomCtrl.text.trim(),
      _nomCtrl.text.trim(),
    ].where((p) => p.isNotEmpty).join(' ');
    _displayEmail = email;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final user = SupabaseService.client.auth.currentUser;
    if (user == null) {
      _snack('Vous devez être connecté.', error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      String? nullable(TextEditingController c) {
        final v = c.text.trim();
        return v.isEmpty ? null : v;
      }

      final userPayload = <String, dynamic>{
        'nom': _nomCtrl.text.trim(),
        if (_hasPrenomColumn) 'prenom': _prenomCtrl.text.trim(),
        'telephone': nullable(_telCtrl),
        'ville': nullable(_villeCtrl),
        'cin': nullable(_cinCtrl)?.toUpperCase(),
        'sexe': _sexe,
      };

      await SupabaseService.client
          .from('utilisateurs')
          .update(userPayload)
          .eq('id', user.id);

      await SupabaseService.client.from('clients').upsert({
        'id': user.id,
        'code_postal': nullable(_cpCtrl),
      });

      if (!mounted) return;
      setState(() {
        _displayName = [
          if (_hasPrenomColumn) _prenomCtrl.text.trim(),
          _nomCtrl.text.trim(),
        ].where((p) => p.isNotEmpty).join(' ');
        _editing = false;
      });
      _snack('Profil mis à jour avec succès.');
    } on PostgrestException catch (e) {
      _snack('Échec de la sauvegarde : ${e.message}', error: true);
    } catch (_) {
      _snack('Erreur inattendue lors de la sauvegarde.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancelEdit() {
    _formKey.currentState?.reset();
    _loadProfile().then((_) {
      if (mounted) setState(() => _editing = false);
    });
  }

  // ─── Photo de profil ──────────────────────────────────────────────────────

  void _showPhotoSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.backgroundWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppTheme.primaryOrange,
              ),
              title: const Text('Choisir depuis la galerie'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_camera_outlined,
                color: AppTheme.primaryOrange,
              ),
              title: const Text('Prendre une photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            if (_photoUrl != null)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.errorColor,
                ),
                title: const Text(
                  'Supprimer la photo',
                  style: TextStyle(color: AppTheme.errorColor),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _removePhoto();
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
      if (file == null) return;

      final user = SupabaseService.client.auth.currentUser;
      if (user == null) throw Exception('Vous devez être connecté.');

      setState(() => _uploading = true);
      final bytes = await file.readAsBytes();
      final dotIndex = file.name.lastIndexOf('.');
      final ext = dotIndex == -1 ? 'jpg' : file.name.substring(dotIndex + 1);

      final oldPath =
          _photoUrl == null ? null : StorageService.pathFromPublicUrl(_photoUrl!);
      final newPath = '${user.id}/avatar.${ext.toLowerCase()}';
      if (oldPath != null && oldPath != newPath) {
        try {
          await _storage.deleteProfileImage(oldPath);
        } catch (_) {}
      }

      final url = await _storage.uploadProfileImage(
        userId: user.id,
        fileBytes: bytes,
        fileExtension: ext,
      );

      await SupabaseService.client
          .from('utilisateurs')
          .update({'photo_profil': url}).eq('id', user.id);

      if (!mounted) return;
      setState(() => _photoUrl = url);
      _snack('Photo de profil mise à jour.');
    } on PostgrestException catch (e) {
      _snack(
        'Photo envoyée mais profil non mis à jour : ${e.message}',
        error: true,
      );
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removePhoto() async {
    final user = SupabaseService.client.auth.currentUser;
    if (user == null || _photoUrl == null) return;
    setState(() => _uploading = true);
    try {
      final oldPath = StorageService.pathFromPublicUrl(_photoUrl!);
      if (oldPath != null) {
        try {
          await _storage.deleteProfileImage(oldPath);
        } catch (_) {}
      }
      await SupabaseService.client
          .from('utilisateurs')
          .update({'photo_profil': null}).eq('id', user.id);
      if (!mounted) return;
      setState(() => _photoUrl = null);
      _snack('Photo de profil supprimée.');
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // ─── Actions du compte ────────────────────────────────────────────────────

  Future<void> _signOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Se déconnecter ?',
          style: TextStyle(
            color: AppTheme.navyBlue,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: const Text(
          'Vous devrez vous reconnecter pour accéder à votre espace client.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Annuler',
              style: TextStyle(color: AppTheme.mutedText),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 42)),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await SupabaseService.client.auth.signOut();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        (_) => false,
      );
    } on AuthException catch (e) {
      _snack('Déconnexion impossible : ${e.message}', error: true);
    } catch (_) {
      _snack('Erreur inattendue lors de la déconnexion.', error: true);
    }
  }

  Future<void> _deleteProfile() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Supprimer mon compte ?',
          style: TextStyle(
            color: AppTheme.navyBlue,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: const Text(
          'Cette action est définitive. Toutes vos informations seront supprimées et ne pourront pas être récupérées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Annuler',
              style: TextStyle(color: AppTheme.mutedText),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 42),
              backgroundColor: AppTheme.errorColor,
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final user = SupabaseService.client.auth.currentUser;
      if (user == null) throw Exception('Vous devez être connecté.');

      final path =
          _photoUrl == null ? null : StorageService.pathFromPublicUrl(_photoUrl!);
      if (path != null) {
        try {
          await _storage.deleteProfileImage(path);
        } catch (_) {}
      }

      try {
        await SupabaseService.client.rpc('delete_my_account');
      } catch (_) {
        await SupabaseService.client.from('clients').delete().eq('id', user.id);
        await SupabaseService.client
            .from('utilisateurs')
            .delete()
            .eq('id', user.id);
      }

      await SupabaseService.client.auth.signOut();
      if (!mounted) return;
      _snack('Votre profil a été supprimé.');
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        (_) => false,
      );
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
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? AppTheme.errorColor : _kSuccess,
        ),
      );
  }

  String get _initials {
    final parts = _displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightSurface,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.navyBlue,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Text(
          'Mon Profil',
          style: TextStyle(
            color: AppTheme.navyBlue,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.lightGrayBorder),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryOrange),
      );
    }

    if (_unauthenticated) {
      return _ProfileStateView(
        icon: Icons.lock_outline_rounded,
        title: 'Connexion requise',
        subtitle: 'Connectez-vous pour consulter et modifier votre profil.',
        actionLabel: 'Se connecter',
        onAction: () => Navigator.of(context).pushNamed(AppRoutes.login),
      );
    }

    if (_error != null) {
      return _ProfileStateView(
        icon: Icons.error_outline_rounded,
        iconColor: AppTheme.errorColor,
        title: 'Chargement impossible',
        subtitle: _error!,
        actionLabel: 'Réessayer',
        onAction: _loadProfile,
      );
    }

    return RefreshIndicator(
      color: AppTheme.primaryOrange,
      onRefresh: _loadProfile,
      child: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _buildHeaderCard(),
              const SizedBox(height: 14),
              _buildQuickLinksCard(),
              const SizedBox(height: 14),
              _buildInfoCard(),
              const SizedBox(height: 14),
              _buildActionsCard(),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child, EdgeInsetsGeometry? padding}) => Container(
        width: double.infinity,
        padding: padding ?? const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.lightGrayBorder),
          boxShadow: [
            BoxShadow(
              color: AppTheme.navyBlue.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: child,
      );

  Widget _buildHeaderCard() {
    final hasPhoto = _photoUrl != null && _photoUrl!.isNotEmpty;

    return _card(
      child: Column(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: AppTheme.lightOrangeSurface,
                foregroundImage: hasPhoto ? NetworkImage(_photoUrl!) : null,
                onForegroundImageError: hasPhoto ? (_, _) {} : null,
                child: Text(
                  _initials,
                  style: const TextStyle(
                    color: AppTheme.primaryOrange,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (_uploading)
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.black38,
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 3,
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  onTap: _uploading ? null : _showPhotoSourceSheet,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryOrange,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.photo_camera_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _displayName.isEmpty ? 'Utilisateur' : _displayName,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _displayEmail,
            style: const TextStyle(color: AppTheme.mutedText, fontSize: 13.5),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.lightOrangeSurface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Client',
              style: TextStyle(
                color: AppTheme.primaryOrange,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppTheme.lightGrayBorder),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatColumn(label: 'Demandes', value: '$_demandesCount'),
              _statDivider(),
              _StatColumn(label: 'Devis', value: '$_devisCount'),
              _statDivider(),
              _StatColumn(label: 'Avis publiés', value: '$_evaluationsCount'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statDivider() => Container(
        width: 1,
        height: 28,
        color: AppTheme.lightGrayBorder,
      );

  Widget _buildQuickLinksCard() {
    return _card(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(
              Icons.receipt_long_outlined,
              color: AppTheme.primaryOrange,
            ),
            title: const Text(
              'Mes devis',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.navyBlue,
              ),
            ),
            subtitle: const Text(
              'Consulter, accepter ou refuser les devis reçus',
              style: TextStyle(fontSize: 12, color: AppTheme.mutedText),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.mutedText,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const DevisPage()),
            ),
          ),
          const Divider(height: 1, color: AppTheme.lightGrayBorder),
          ListTile(
            leading: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: AppTheme.primaryOrange,
            ),
            title: const Text(
              'Messagerie',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.navyBlue,
              ),
            ),
            subtitle: const Text(
              'Discuter en direct avec vos artisans',
              style: TextStyle(fontSize: 12, color: AppTheme.mutedText),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.mutedText,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const MessagesPage()),
            ),
          ),
          const Divider(height: 1, color: AppTheme.lightGrayBorder),
          ListTile(
            leading: const Icon(
              Icons.star_outline_rounded,
              color: AppTheme.primaryOrange,
            ),
            title: const Text(
              'Mes évaluations',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.navyBlue,
              ),
            ),
            subtitle: const Text(
              'Noter vos interventions clôturées',
              style: TextStyle(fontSize: 12, color: AppTheme.mutedText),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.mutedText,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const EvaluationPage()),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration(String label, {IconData? icon}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppTheme.lightGrayBorder),
    );
    return InputDecoration(
      labelText: label,
      prefixIcon: icon == null ? null : Icon(icon, size: 20),
      filled: true,
      fillColor: _editing ? AppTheme.backgroundWhite : AppTheme.lightSurface,
      border: border,
      enabledBorder: border,
      disabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.primaryOrange, width: 1.4),
      ),
    );
  }

  static const TextStyle _fieldStyle =
      TextStyle(color: AppTheme.navyBlue, fontSize: 15);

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
                  child: Text(
                    'Informations personnelles',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.navyBlue,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => _editing
                          ? _cancelEdit()
                          : setState(() => _editing = true),
                  child: Text(
                    _editing ? 'Annuler' : 'Modifier',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_hasPrenomColumn) ...[
              TextFormField(
                controller: _prenomCtrl,
                enabled: _editing,
                style: _fieldStyle,
                textCapitalization: TextCapitalization.words,
                decoration:
                    _fieldDecoration('Prénom', icon: Icons.badge_outlined),
                validator: FormValidators.firstName,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _nomCtrl,
              enabled: _editing,
              style: _fieldStyle,
              textCapitalization: TextCapitalization.words,
              decoration: _fieldDecoration(
                _hasPrenomColumn ? 'Nom' : 'Nom complet',
                icon: Icons.person_outline_rounded,
              ),
              validator: FormValidators.lastName,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailCtrl,
              enabled: false,
              style: const TextStyle(color: AppTheme.mutedText, fontSize: 15),
              decoration: _fieldDecoration('Email', icon: Icons.mail_outline),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _telCtrl,
              enabled: _editing,
              style: _fieldStyle,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 15,
              decoration: _fieldDecoration(
                'Téléphone',
                icon: Icons.phone_outlined,
              ).copyWith(counterText: ''),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? null : FormValidators.phone(v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _villeCtrl,
              enabled: _editing,
              style: _fieldStyle,
              textCapitalization: TextCapitalization.words,
              decoration: _fieldDecoration(
                'Ville',
                icon: Icons.location_city_outlined,
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? null : FormValidators.city(v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cpCtrl,
              enabled: _editing,
              style: _fieldStyle,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 5,
              decoration: _fieldDecoration(
                'Code postal',
                icon: Icons.markunread_mailbox_outlined,
              ).copyWith(counterText: ''),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                return v.trim().length == 5
                    ? null
                    : 'Le code postal doit contenir 5 chiffres.';
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cinCtrl,
              enabled: _editing,
              style: _fieldStyle,
              textCapitalization: TextCapitalization.characters,
              decoration: _fieldDecoration(
                'CIN',
                icon: Icons.credit_card_outlined,
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? null : FormValidators.cin(v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _sexe,
              style: _fieldStyle,
              decoration: _fieldDecoration('Sexe', icon: Icons.wc_outlined),
              items: AppConstants.genders
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: _editing ? (v) => setState(() => _sexe = v) : null,
            ),
            if (_editing) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Enregistrer les modifications'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionsCard() {
    return _card(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: AppTheme.navyBlue),
            title: const Text(
              'Se déconnecter',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.navyBlue,
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.mutedText,
            ),
            onTap: _signOut,
          ),
          const Divider(height: 1, color: AppTheme.lightGrayBorder),
          ListTile(
            leading: const Icon(
              Icons.delete_outline_rounded,
              color: AppTheme.errorColor,
            ),
            title: const Text(
              'Supprimer mon compte',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.errorColor,
              ),
            ),
            onTap: _deleteProfile,
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.mutedText,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStateView extends StatelessWidget {
  const _ProfileStateView({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor = AppTheme.mutedText,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: iconColor),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.navyBlue,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.mutedText,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: 190,
                child: ElevatedButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
