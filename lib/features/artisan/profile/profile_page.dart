import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validators.dart';
import '../../../services/metier_service.dart';
import '../../../services/storage_service.dart';
import '../../../services/supabase_service.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../artisan_data.dart';
import '../demandes/demandes_page.dart';
import '../devis/devis_page.dart';
import '../messages/messages_page.dart';
import '../reviews/reviews_page.dart';

const Color _kSuccess = Color(0xFF1E8E5A);

int? _metierIdFromRow(Map<String, dynamic> row) {
  final value = row['id_metier'];
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

/// Écran "Mon Profil" de l'artisan, connecté aux tables Supabase
/// `utilisateurs`, `artisans`, `artisan_metiers`, `metiers`, `demandes`,
/// `devis` (lecture sécurisée) et `evaluations`, ainsi qu'au bucket Storage `avatars`.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.storageService});

  final StorageService? storageService;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final StorageService _storage =
      widget.storageService ?? StorageService();

  final _nomCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _telCtrl = TextEditingController();
  final _villeCtrl = TextEditingController();
  final _cinCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _localisationCtrl = TextEditingController();
  final _newMetierCtrl = TextEditingController();
  bool _addingMetier = false;

  String? _sexe;
  String? _photoUrl;
  bool _disponible = true;
  String _displayName = '';
  String _displayEmail = '';

  List<Map<String, dynamic>> _allMetiers = const [];
  final Set<int> _initialMetierIds = <int>{};
  final Set<int> _selectedMetierIds = <int>{};
  bool _metiersLoaded = false;

  bool _loading = true;
  bool _unauthenticated = false;
  String? _error;
  bool _editing = false;
  bool _saving = false;
  bool _uploading = false;

  int _demandesCount = 0;
  int _devisCount = 0;
  int _avisCount = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    for (final c in [
      _nomCtrl,
      _emailCtrl,
      _telCtrl,
      _villeCtrl,
      _cinCtrl,
      _descriptionCtrl,
      _localisationCtrl,
      _newMetierCtrl,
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

    final client = SupabaseService.isInitialized
        ? SupabaseService.client
        : null;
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
        client
            .from('utilisateurs')
            .select('id, nom, ville, cin, telephone, sexe, photo_profil')
            .eq('id', user.id)
            .maybeSingle(),
        client
            .from('artisans')
            .select('id, description, localisation, disponibilite')
            .eq('id', user.id)
            .maybeSingle(),
        client
            .from('metiers')
            .select('id_metier, nom_metier')
            .order('nom_metier'),
        client
            .from('artisan_metiers')
            .select('metier_id')
            .eq('artisan_id', user.id),
        client.from('demandes').select('id_demande').eq('artisan_id', user.id),
        client
            .from('evaluations')
            .select('id_evaluation')
            .eq('artisan_id', user.id),
        _safeDevisCount(client, user.id),
      ]);

      final userRow = results[0] as Map<String, dynamic>?;
      final artisanRow = results[1] as Map<String, dynamic>?;
      final metiersRows = results[2] as List<dynamic>;
      final artisanMetiersRows = results[3] as List<dynamic>;
      final demandesRows = results[4] as List<dynamic>;
      final evalRows = results[5] as List<dynamic>;
      final devisCount = results[6] as int;

      final currentMetierIds = <int>{
        for (final r in artisanMetiersRows)
          if ((r as Map)['metier_id'] is num) ((r)['metier_id'] as num).toInt(),
      };

      _fill(
        userData: userRow ?? const <String, dynamic>{},
        artisanData: artisanRow ?? const <String, dynamic>{},
        email: user.email ?? '',
      );

      if (!mounted) return;
      setState(() {
        _allMetiers = [
          for (final r in metiersRows) Map<String, dynamic>.from(r as Map),
        ];
        _initialMetierIds
          ..clear()
          ..addAll(currentMetierIds);
        _selectedMetierIds
          ..clear()
          ..addAll(currentMetierIds);
        _metiersLoaded = true;
        _demandesCount = demandesRows.length;
        _avisCount = evalRows.length;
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
          .eq('artisan_id', userId);
      return rows.length;
    } catch (_) {
      // La table `devis` peut ne pas encore être créée ou accessible via RLS.
      return 0;
    }
  }

  void _fill({
    required Map<String, dynamic> userData,
    required Map<String, dynamic> artisanData,
    required String email,
  }) {
    final nom = _s(userData['nom']);
    final sexe = _s(userData['sexe']);
    final photo = _s(userData['photo_profil']);

    _nomCtrl.text = nom;
    _emailCtrl.text = email;
    _telCtrl.text = _s(userData['telephone']);
    _villeCtrl.text = _s(userData['ville']);
    _cinCtrl.text = _s(userData['cin']);
    _descriptionCtrl.text = _s(artisanData['description']);
    _localisationCtrl.text = _s(artisanData['localisation']);

    _sexe = AppConstants.genders.contains(sexe) ? sexe : null;
    _photoUrl = photo.isEmpty ? null : photo;
    _disponible = artisanData['disponibilite'] != false;
    _displayName = nom;
    _displayEmail = email;
  }

  static String _s(dynamic value) =>
      value == null ? '' : value.toString().trim();

  static String? _nullIfEmpty(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  List<String> get _selectedMetierNames => [
    for (final m in _allMetiers)
      if (_metierIdFromRow(m) case final int id)
        if (_selectedMetierIds.contains(id))
          (m['nom_metier']?.toString() ?? ''),
  ].where((name) => name.isNotEmpty).toList();

  Future<void> _showPhotoSourceSheet() async {
    await showModalBottomSheet<void>(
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

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return;

      final ext = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : 'jpg';
      final userId = requireUid();

      if (!mounted) return;
      setState(() => _uploading = true);

      final url = await _storage.uploadProfileImage(
        userId: userId,
        fileBytes: bytes,
        fileExtension: ext,
      );

      await db
          .from('utilisateurs')
          .update({'photo_profil': url})
          .eq('id', userId);

      if (!mounted) return;
      setState(() => _photoUrl = url);
      _snack('Photo de profil mise à jour.');
    } on PostgrestException catch (e) {
      _snack('Mise à jour de la photo impossible : ${e.message}', error: true);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removePhoto() async {
    final userId = db.auth.currentUser?.id;
    if (userId == null) return;

    setState(() => _uploading = true);
    try {
      final path = _photoUrl == null
          ? null
          : StorageService.pathFromPublicUrl(_photoUrl!);
      if (path != null) {
        try {
          await _storage.deleteProfileImage(path);
        } catch (_) {}
      }

      await db
          .from('utilisateurs')
          .update({'photo_profil': null})
          .eq('id', userId);

      if (!mounted) return;
      setState(() => _photoUrl = null);
      _snack('Photo de profil supprimée.');
    } on PostgrestException catch (e) {
      _snack('Suppression de la photo impossible : ${e.message}', error: true);
    } catch (_) {
      _snack('Erreur lors de la suppression de la photo.', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _addNewMetier() async {
    final raw = _newMetierCtrl.text.trim();
    if (raw.isEmpty) {
      _snack('Veuillez saisir le nom du métier.', error: true);
      return;
    }
    final userId = db.auth.currentUser?.id;
    if (userId == null) {
      _snack('Vous devez être connecté.', error: true);
      return;
    }

    setState(() => _addingMetier = true);
    try {
      final metierService = MetierService(client: db);
      final metier = await metierService.createOrGet(raw);
      await metierService.linkToArtisan(
        artisanId: userId,
        metierId: metier.idMetier,
      );
      final refreshed = await metierService.fetchAll();
      if (!mounted) return;
      setState(() {
        _allMetiers = [
          for (final m in refreshed)
            {'id_metier': m.idMetier, 'nom_metier': m.nomMetier},
        ];
        _selectedMetierIds.add(metier.idMetier);
        _initialMetierIds.add(metier.idMetier);
        _metiersLoaded = true;
        _newMetierCtrl.clear();
      });
      _snack('Métier "${metier.nomMetier}" ajouté et associé.');
    } on PostgrestException catch (e) {
      _snack('Impossible d\'ajouter le métier : ${e.message}', error: true);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _addingMetier = false);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final userId = db.auth.currentUser?.id;
    if (userId == null) {
      _snack('Vous devez être connecté.', error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final cleanNom = _nomCtrl.text.trim();
      final cleanCin = _cinCtrl.text.trim().toUpperCase();

      await db
          .from('utilisateurs')
          .update({
            'nom': cleanNom,
            'telephone': _nullIfEmpty(_telCtrl.text),
            'ville': _nullIfEmpty(_villeCtrl.text),
            'cin': cleanCin.isEmpty ? null : cleanCin,
            'sexe': _sexe,
          })
          .eq('id', userId);

      await db
          .from('artisans')
          .update({
            'description': _nullIfEmpty(_descriptionCtrl.text),
            'localisation': _nullIfEmpty(_localisationCtrl.text),
            'disponibilite': _disponible,
          })
          .eq('id', userId);

      if (_metiersLoaded && _allMetiers.isNotEmpty) {
        final toAdd = _selectedMetierIds.difference(_initialMetierIds);
        final toRemove = _initialMetierIds.difference(_selectedMetierIds);
        if (toAdd.isNotEmpty) {
          await db.from('artisan_metiers').insert([
            for (final metierId in toAdd)
              {'artisan_id': userId, 'metier_id': metierId},
          ]);
        }
        if (toRemove.isNotEmpty) {
          await db
              .from('artisan_metiers')
              .delete()
              .eq('artisan_id', userId)
              .inFilter('metier_id', toRemove.toList());
        }
        _initialMetierIds
          ..clear()
          ..addAll(_selectedMetierIds);
      }

      if (!mounted) return;
      setState(() {
        _displayName = cleanNom;
        _cinCtrl.text = cleanCin;
        _editing = false;
      });
      _snack('Informations enregistrées avec succès.');
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        _snack(
          'Ce numéro de CIN est déjà utilisé par un autre compte.',
          error: true,
        );
      } else {
        _snack('Enregistrement impossible : ${e.message}', error: true);
      }
    } catch (_) {
      _snack('Erreur inattendue lors de l\'enregistrement.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
          'Vous devrez vous reconnecter pour accéder à votre espace artisan.',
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
      await db.auth.signOut();
      if (!mounted) return;
      goToLogin(context);
    } on AuthException catch (e) {
      _snack('Déconnexion impossible : ${e.message}', error: true);
    } catch (_) {
      _snack('Erreur inattendue lors de la déconnexion.', error: true);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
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
          'Cette action est définitive. La suppression effective du compte '
          'nécessite une validation serveur et n\'est pas exécutée depuis '
          'cet écran pour le moment.',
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
            child: const Text('Compris'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _snack(
        'Aucune suppression n\'a été exécutée. Contactez l\'administrateur '
        'ou validez la fonction serveur dédiée.',
      );
    }
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppTheme.errorColor : _kSuccess,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.lightSurface,
      appBar: AppBar(
        title: const Text(
          'Mon Profil',
          style: TextStyle(
            color: AppTheme.navyBlue,
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
        backgroundColor: AppTheme.backgroundWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        actions: const [NotificationBell()],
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
        onAction: () => goToLogin(context),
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
              _buildMenuCard(),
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

  Widget _card({required Widget child, EdgeInsetsGeometry? padding}) =>
      Container(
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
    return _card(
      child: Column(
        children: [
          Stack(
            children: [
              ProfileAvatar(url: _photoUrl, radius: 48),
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
            _displayName.isEmpty ? 'Artisan' : _displayName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _displayEmail,
            textAlign: TextAlign.center,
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
              'Artisan',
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
              _StatColumn(label: 'Demandes reçues', value: '$_demandesCount'),
              _statDivider(),
              _StatColumn(label: 'Devis envoyés', value: '$_devisCount'),
              _statDivider(),
              _StatColumn(label: 'Avis reçus', value: '$_avisCount'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statDivider() =>
      Container(width: 1, height: 28, color: AppTheme.lightGrayBorder);

  Widget _buildMenuCard() {
    return _card(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _MenuTile(
            icon: Icons.assignment_outlined,
            title: 'Mes demandes',
            subtitle: 'Consulter et gérer les demandes reçues des clients',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const DemandesPage()),
            ),
          ),
          const Divider(height: 1, color: AppTheme.lightGrayBorder),
          _MenuTile(
            icon: Icons.receipt_long_outlined,
            title: 'Mes devis',
            subtitle: 'Consulter et gérer les devis envoyés',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const DevisPage()),
            ),
          ),
          const Divider(height: 1, color: AppTheme.lightGrayBorder),
          _MenuTile(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Messagerie',
            subtitle: 'Discuter avec les clients',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const MessagesPage()),
            ),
          ),
          const Divider(height: 1, color: AppTheme.lightGrayBorder),
          _MenuTile(
            icon: Icons.star_outline_rounded,
            title: 'Mes évaluations',
            subtitle: 'Consulter les avis et les notes reçus',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ReviewsPage()),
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
        borderSide: const BorderSide(color: AppTheme.primaryOrange, width: 1.5),
      ),
    );
  }

  TextStyle get _fieldStyle => TextStyle(
    color: _editing ? AppTheme.navyBlue : const Color(0xFF4B5563),
    fontSize: 15,
    fontWeight: FontWeight.w500,
  );

  Widget _buildInfoCard() {
    final selectedNames = _selectedMetierNames;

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
                TextButton.icon(
                  onPressed: _saving
                      ? null
                      : () {
                          if (_editing) {
                            _loadProfile();
                          }
                          setState(() => _editing = !_editing);
                        },
                  icon: Icon(
                    _editing ? Icons.close_rounded : Icons.edit_outlined,
                    size: 18,
                  ),
                  label: Text(_editing ? 'Annuler' : 'Modifier'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nomCtrl,
              enabled: _editing,
              style: _fieldStyle,
              textCapitalization: TextCapitalization.words,
              decoration: _fieldDecoration('Nom', icon: Icons.person_outline),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Le nom est requis.' : null,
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
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? null
                  : FormValidators.phone(v),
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
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? null
                  : FormValidators.city(v),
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
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? null
                  : FormValidators.cin(v),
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
            const SizedBox(height: 12),
            TextFormField(
              controller: _localisationCtrl,
              enabled: _editing,
              style: _fieldStyle,
              decoration: _fieldDecoration(
                'Localisation',
                icon: Icons.place_outlined,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionCtrl,
              enabled: _editing,
              style: _fieldStyle,
              maxLines: 4,
              decoration: _fieldDecoration(
                'Description professionnelle',
                icon: Icons.work_outline_rounded,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Métiers exercés',
              style: TextStyle(
                color: AppTheme.navyBlue,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (!_editing)
              selectedNames.isEmpty
                  ? const Text(
                      'Aucun métier renseigné.',
                      style: TextStyle(color: AppTheme.mutedText, fontSize: 13),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final name in selectedNames)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.lightOrangeSurface,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              name,
                              style: const TextStyle(
                                color: AppTheme.primaryOrange,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    )
            else if (_allMetiers.isEmpty)
              const Text(
                'Aucun métier disponible dans la base.',
                style: TextStyle(color: AppTheme.mutedText, fontSize: 13),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final m in _allMetiers)
                    if (_metierIdFromRow(m) case final int id)
                      FilterChip(
                        label: Text(m['nom_metier']?.toString() ?? ''),
                        selected: _selectedMetierIds.contains(id),
                        selectedColor: AppTheme.lightOrangeSurface,
                        checkmarkColor: AppTheme.primaryOrange,
                        labelStyle: TextStyle(
                          color: _selectedMetierIds.contains(id)
                              ? AppTheme.primaryOrange
                              : AppTheme.navyBlue,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                        side: const BorderSide(color: AppTheme.lightGrayBorder),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedMetierIds.add(id);
                            } else {
                              _selectedMetierIds.remove(id);
                            }
                          });
                        },
                      ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newMetierCtrl,
                    enabled: !_addingMetier && !_saving,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Ajouter un nouveau métier...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.lightGrayBorder,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 104,
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: (_addingMetier || _saving)
                        ? null
                        : _addNewMetier,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(104, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    icon: _addingMetier
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Ajouter'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: _editing
                    ? AppTheme.backgroundWhite
                    : AppTheme.lightSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.lightGrayBorder),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _disponible,
                activeThumbColor: AppTheme.primaryOrange,
                title: const Text(
                  'Disponibilité',
                  style: TextStyle(
                    color: AppTheme.navyBlue,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  _disponible ? 'Disponible' : 'Indisponible',
                  style: TextStyle(
                    color: _disponible ? _kSuccess : AppTheme.mutedText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onChanged: _editing
                    ? (v) => setState(() => _disponible = v)
                    : null,
              ),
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
            onTap: _confirmDeleteAccount,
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
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, color: AppTheme.mutedText),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.primaryOrange),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: AppTheme.navyBlue,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: AppTheme.mutedText),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppTheme.mutedText,
      ),
      onTap: onTap,
    );
  }
}

class _ProfileStateView extends StatelessWidget {
  const _ProfileStateView({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
    this.iconColor = AppTheme.navyBlue,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: iconColor),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.navyBlue,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.mutedText, fontSize: 13.5),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(minimumSize: const Size(180, 46)),
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// Formulaire de modification du profil conservé pour compatibilité.
/// Retourne `true` si enregistré.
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
      'nom',
      'ville',
      'telephone',
      'localisation',
      'description',
    ])
      k: TextEditingController(text: widget.profile[k]?.toString() ?? ''),
  };
  late String? _photoUrl = widget.profile['photo_profil']?.toString();
  late bool _dispo = widget.profile['disponibilite'] != false;
  bool _saving = false;
  bool _uploading = false;
  List<Map<String, dynamic>> _allMetiers = const [];
  final Set<int> _initialMetierIds = <int>{};
  final Set<int> _selectedMetierIds = <int>{};
  bool _loadingMetiers = true;
  String? _metierLoadError;
  final TextEditingController _newMetierCtrl = TextEditingController();
  bool _addingMetier = false;

  @override
  void initState() {
    super.initState();
    _loadMetiers();
  }

  Future<void> _addNewMetier() async {
    final raw = _newMetierCtrl.text.trim();
    if (raw.isEmpty) {
      showSnack(context, 'Veuillez saisir le nom du métier.');
      return;
    }
    final userId = db.auth.currentUser?.id;
    if (userId == null) {
      showSnack(context, 'Vous devez être connecté.');
      return;
    }

    setState(() => _addingMetier = true);
    try {
      final metierService = MetierService(client: db);
      final metier = await metierService.createOrGet(raw);
      await metierService.linkToArtisan(
        artisanId: userId,
        metierId: metier.idMetier,
      );
      final refreshed = await metierService.fetchAll();
      if (!mounted) return;
      setState(() {
        _allMetiers = [
          for (final m in refreshed)
            {'id_metier': m.idMetier, 'nom_metier': m.nomMetier},
        ];
        _selectedMetierIds.add(metier.idMetier);
        _initialMetierIds.add(metier.idMetier);
        _loadingMetiers = false;
        _metierLoadError = null;
        _newMetierCtrl.clear();
      });
      showSnack(context, 'Métier "${metier.nomMetier}" ajouté et associé.');
    } on PostgrestException catch (e) {
      if (mounted) {
        showSnack(context, 'Impossible d\'ajouter le métier : ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        showSnack(context, e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _addingMetier = false);
    }
  }

  Future<void> _loadMetiers() async {
    if (mounted) {
      setState(() {
        _loadingMetiers = true;
        _metierLoadError = null;
      });
    }
    try {
      final uid = requireUid();
      final results = await Future.wait<List<dynamic>>([
        db.from('metiers').select('id_metier, nom_metier').order('nom_metier'),
        db.from('artisan_metiers').select('metier_id').eq('artisan_id', uid),
      ]);
      if (!mounted) return;
      final current = <int>{
        for (final r in results[1])
          if (r['metier_id'] is num) (r['metier_id'] as num).toInt(),
      };
      setState(() {
        _allMetiers = [
          for (final r in results[0]) Map<String, dynamic>.from(r as Map),
        ];
        _initialMetierIds
          ..clear()
          ..addAll(current);
        _selectedMetierIds
          ..clear()
          ..addAll(current);
        _loadingMetiers = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingMetiers = false;
          _metierLoadError = 'Impossible de charger les métiers.';
        });
      }
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    _newMetierCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        imageQuality: 80,
      );
      if (x == null || !mounted) return;
      setState(() => _uploading = true);
      final bytes = await x.readAsBytes();
      if (!mounted || bytes.isEmpty) return;
      final path = '${requireUid()}.jpg';
      final storage = db.storage.from(kAvatarBucket);
      await storage.uploadBinary(
        path,
        bytes,
        fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
      );
      final url =
          '${storage.getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
      if (!mounted) return;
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
      await db
          .from('utilisateurs')
          .update({
            'nom': _c['nom']!.text.trim(),
            'ville': _nullIfEmpty(_c['ville']!.text),
            'telephone': _nullIfEmpty(_c['telephone']!.text),
            'photo_profil': _photoUrl,
          })
          .eq('id', uid);
      await db
          .from('artisans')
          .update({
            'description': _nullIfEmpty(_c['description']!.text),
            'localisation': _nullIfEmpty(_c['localisation']!.text),
            'disponibilite': _dispo,
          })
          .eq('id', uid);
      if (!_loadingMetiers && _allMetiers.isNotEmpty) {
        final toAdd = _selectedMetierIds.difference(_initialMetierIds);
        final toRemove = _initialMetierIds.difference(_selectedMetierIds);
        if (toAdd.isNotEmpty) {
          await db.from('artisan_metiers').insert([
            for (final metierId in toAdd)
              {'artisan_id': uid, 'metier_id': metierId},
          ]);
        }
        if (toRemove.isNotEmpty) {
          await db
              .from('artisan_metiers')
              .delete()
              .eq('artisan_id', uid)
              .inFilter('metier_id', toRemove.toList());
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, 'Enregistrement impossible : $e');
      }
    }
  }

  Widget _field(
    String key,
    String label, {
    int lines = 1,
    bool required = false,
    TextInputType? type,
  }) {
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
            borderSide: BorderSide.none,
          ),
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
      backgroundColor: AppTheme.lightSurface,
      appBar: AppBar(
        title: const Text(
          'Modifier mes informations',
          style: TextStyle(color: AppTheme.navyBlue),
        ),
        backgroundColor: AppTheme.backgroundWhite,
        iconTheme: const IconThemeData(color: AppTheme.navyBlue),
        elevation: 0.5,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Stack(
                children: [
                  UserAvatar(
                    url: _photoUrl,
                    name: _c['nom']!.text.isEmpty ? 'A' : _c['nom']!.text,
                    radius: 54,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: AppTheme.primaryOrange,
                      child: _uploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                                size: 18,
                              ),
                              onPressed: _pickPhoto,
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _field('nom', 'Nom complet', required: true),
            _field('ville', 'Ville'),
            _field('localisation', 'Localisation'),
            _field('telephone', 'Téléphone', type: TextInputType.phone),
            _field('description', 'À propos de moi', lines: 5),
            const SizedBox(height: 6),
            const Text(
              'Mes métiers',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_loadingMetiers)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(color: AppTheme.primaryOrange),
              )
            else if (_metierLoadError != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _metierLoadError!,
                    style: const TextStyle(color: AppTheme.errorColor),
                  ),
                  TextButton(
                    onPressed: _loadingMetiers ? null : _loadMetiers,
                    child: const Text('Réessayer'),
                  ),
                ],
              )
            else if (_allMetiers.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Aucun métier disponible pour le moment.',
                  style: TextStyle(color: AppTheme.mutedText),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final m in _allMetiers)
                    if (_metierIdFromRow(m) case final int id)
                      FilterChip(
                        label: Text(m['nom_metier']?.toString() ?? ''),
                        selected: _selectedMetierIds.contains(id),
                        selectedColor: AppTheme.lightOrangeSurface,
                        checkmarkColor: AppTheme.primaryOrange,
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedMetierIds.add(id);
                            } else {
                              _selectedMetierIds.remove(id);
                            }
                          });
                        },
                      ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newMetierCtrl,
                    enabled: !_addingMetier && !_saving,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Ajouter un nouveau métier...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.lightGrayBorder,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 104,
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: (_addingMetier || _saving)
                        ? null
                        : _addNewMetier,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(104, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    icon: _addingMetier
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Ajouter'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              value: _dispo,
              activeThumbColor: AppTheme.primaryOrange,
              title: const Text('Disponible pour de nouvelles demandes'),
              onChanged: (v) => setState(() => _dispo = v),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: (_saving || _uploading) ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('ENREGISTRER'),
            ),
          ],
        ),
      ),
    );
  }
}
