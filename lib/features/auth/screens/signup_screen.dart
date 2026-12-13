import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/auth_error_mapper.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validators.dart';
import '../../../services/auth_service.dart';
import '../../../services/metier_service.dart';
import '../../../services/supabase_service.dart';
import '../../../shared/components/selection_option_button.dart';
import '../../../shared/widgets/auth_text_field.dart';
import '../../../shared/widgets/fix_it_logo.dart';
import '../../../shared/widgets/primary_button.dart';

/// Page d'inscription de l'application Fix It.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    this.imagePickerOverride,
    this.authService,
  });

  /// Permet d'injecter un sélecteur d'image alternatif lors des tests.
  final Future<XFile?> Function()? imagePickerOverride;

  /// Permet d'injecter un service d'authentification lors des tests.
  final AuthService? authService;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _confirmPasswordFieldKey = GlobalKey<FormFieldState<String>>();
  final _imagePicker = ImagePicker();

  late final AuthService _defaultAuthService = AuthService();

  AuthService get _authService => widget.authService ?? _defaultAuthService;

  final _customProfessionController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cinController = TextEditingController();
  final _cityController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _customProfessionFocusNode = FocusNode();
  final _lastNameFocusNode = FocusNode();
  final _firstNameFocusNode = FocusNode();
  final _emailFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _cinFocusNode = FocusNode();
  final _cityFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();

  String _selectedAccountType = AppConstants.roleArtisan;
  final Set<String> _selectedProfessions = <String>{};
  String? _selectedGender;
  Uint8List? _profileImageBytes;
  String _profileImageExtension = 'jpg';
  List<String> _availableProfessions = AppConstants.professions;
  bool _hasSubmittedOnce = false;
  bool _isSubmitting = false;
  String? _authErrorMessage;

  bool get _isArtisan => _selectedAccountType == AppConstants.roleArtisan;
  bool get _isOtherSelected =>
      _isArtisan &&
      _selectedProfessions.contains(AppConstants.otherProfession);

  @override
  void initState() {
    super.initState();
    _loadProfessions();
  }

  Future<void> _loadProfessions() async {
    if (!SupabaseService.isInitialized) return;
    try {
      final metiers = await MetierService().fetchAll();
      if (!mounted || metiers.isEmpty) return;
      final names = metiers
          .map((m) => m.nomMetier.trim())
          .where((n) => n.isNotEmpty && n != AppConstants.otherProfession)
          .toList();
      setState(() {
        _availableProfessions = [...names, AppConstants.otherProfession];
      });
    } catch (_) {
      // Conserve la liste par défaut si le chargement échoue.
    }
  }

  @override
  void dispose() {
    _customProfessionController.dispose();
    _lastNameController.dispose();
    _firstNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _cinController.dispose();
    _cityController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    _customProfessionFocusNode.dispose();
    _lastNameFocusNode.dispose();
    _firstNameFocusNode.dispose();
    _emailFocusNode.dispose();
    _phoneFocusNode.dispose();
    _cinFocusNode.dispose();
    _cityFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  void _clearAuthError() {
    if (_authErrorMessage != null) {
      setState(() {
        _authErrorMessage = null;
      });
    }
  }

  Future<void> _pickProfileImage() async {
    try {
      final XFile? picked = widget.imagePickerOverride != null
          ? await widget.imagePickerOverride!()
          : await _imagePicker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 85,
              maxWidth: 1024,
            );

      // Si l'utilisateur annule la sélection, on conserve l'image précédente.
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (!mounted || bytes.isEmpty) return;

      final dotIndex = picked.name.lastIndexOf('.');
      final ext = dotIndex == -1
          ? 'jpg'
          : picked.name.substring(dotIndex + 1).toLowerCase();

      setState(() {
        _profileImageBytes = bytes;
        _profileImageExtension = ext.isEmpty ? 'jpg' : ext;
        _authErrorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Impossible d\'accéder à la galerie pour le moment.',
            ),
            backgroundColor: AppTheme.errorColor,
          ),
        );
    }
  }

  void _removeProfileImage() {
    setState(() {
      _profileImageBytes = null;
    });
  }

  void _selectAccountType(String type) {
    if (_selectedAccountType == type) return;
    setState(() {
      _selectedAccountType = type;
      _authErrorMessage = null;
      if (!_isArtisan) {
        _selectedProfessions.clear();
        _customProfessionController.clear();
      }
    });
  }

  void _toggleProfession(String profession) {
    setState(() {
      _authErrorMessage = null;
      if (_selectedProfessions.contains(profession)) {
        _selectedProfessions.remove(profession);
        if (profession == AppConstants.otherProfession) {
          _customProfessionController.clear();
        }
      } else {
        _selectedProfessions.add(profession);
      }
    });
  }

  void _selectGender(String gender) {
    setState(() {
      _selectedGender = gender;
      _authErrorMessage = null;
    });
  }

  Future<void> _onSignUpPressed() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _hasSubmittedOnce = true;
      _authErrorMessage = null;
    });

    final formValid = _formKey.currentState?.validate() ?? false;
    final photoValid =
        _profileImageBytes != null && _profileImageBytes!.isNotEmpty;
    final professionValid = !_isArtisan || _selectedProfessions.isNotEmpty;
    final customProfessionValid =
        !_isOtherSelected || _customProfessionController.text.trim().isNotEmpty;
    final genderValid = _selectedGender != null;

    if (!formValid ||
        !photoValid ||
        !professionValid ||
        !customProfessionValid ||
        !genderValid) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    AuthSignUpResult? result;
    try {
      final standardProfessions = _selectedProfessions
          .where((profession) => profession != AppConstants.otherProfession)
          .toList();

      result = await _authService.signUp(
        email: _emailController.text,
        password: _passwordController.text,
        nom: _lastNameController.text,
        prenom: _firstNameController.text,
        role: _isArtisan ? 'artisan' : 'client',
        telephone: _phoneController.text,
        ville: _cityController.text,
        cin: _cinController.text,
        sexe: _selectedGender!,
        selectedProfessions: standardProfessions,
        customProfession:
            _isOtherSelected ? _customProfessionController.text.trim() : null,
        profileImageBytes: _profileImageBytes,
        profileImageExtension: _profileImageExtension,
      );
    } on AppAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _authErrorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _authErrorMessage = AuthErrorMapper.map(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }

    if (!mounted || result == null) return;

    const message = 'Compte créé et profil enregistré avec succès.';

    final messenger = ScaffoldMessenger.of(context);
    _navigateToLogin(hideSnackBar: false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppTheme.navyBlue,
        ),
      );
  }

  void _navigateToLogin({bool hideSnackBar = true}) {
    if (hideSnackBar) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    }
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppTheme.navyBlue,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _buildInlineError(String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Text(
        message,
        style: const TextStyle(
          color: AppTheme.errorColor,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildProfileImagePicker() {
    final imageBytes = _profileImageBytes;
    final hasImage = imageBytes != null;
    const double avatarSize = 112;

    return Center(
      child: Column(
        children: [
          GestureDetector(
            onTap: _isSubmitting ? null : _pickProfileImage,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: avatarSize,
                  height: avatarSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.backgroundWhite,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.navyBlue.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  foregroundDecoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.primaryOrange,
                      width: 2.2,
                    ),
                  ),
                  child: hasImage
                      ? ClipOval(
                          child: Image.memory(
                            imageBytes,
                            fit: BoxFit.cover,
                            width: avatarSize,
                            height: avatarSize,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.person_rounded,
                              color: AppTheme.navyBlue,
                              size: 42,
                            ),
                          ),
                        )
                      : const Center(
                          child: Icon(
                            Icons.camera_alt_rounded,
                            color: AppTheme.primaryOrange,
                            size: 38,
                          ),
                        ),
                ),
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryOrange,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.backgroundWhite,
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryOrange.withValues(alpha: 0.3),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.edit_rounded,
                      color: AppTheme.backgroundWhite,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: hasImage
                ? Wrap(
                    key: const ValueKey<String>('photo_actions'),
                    spacing: 16,
                    runSpacing: 4,
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: _isSubmitting ? null : _pickProfileImage,
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 18,
                          color: AppTheme.primaryOrange,
                        ),
                        label: const Text(
                          'Changer',
                          style: TextStyle(
                            color: AppTheme.primaryOrange,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: const Size(44, 38),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _isSubmitting ? null : _removeProfileImage,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: AppTheme.errorColor,
                        ),
                        label: const Text(
                          'Supprimer',
                          style: TextStyle(
                            color: AppTheme.errorColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.errorColor,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: const Size(44, 38),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  )
                : TextButton.icon(
                    key: const ValueKey<String>('add_photo_btn'),
                    onPressed: _isSubmitting ? null : _pickProfileImage,
                    icon: const Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 18,
                      color: AppTheme.primaryOrange,
                    ),
                    label: const Text(
                      'Ajouter une photo de profil',
                      style: TextStyle(
                        color: AppTheme.primaryOrange,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: const Size(44, 38),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfessionsSection(bool showProfessionError) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: _isArtisan
          ? Column(
              key: const ValueKey<String>('artisan_professions'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 22),
                _buildSectionTitle('Votre travail'),
                const SizedBox(height: 4),
                const Text(
                  'Sélectionnez un ou plusieurs métiers',
                  style: TextStyle(
                    color: AppTheme.mutedText,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _availableProfessions.map((profession) {
                    final isSelected =
                        _selectedProfessions.contains(profession);
                    return SelectionOptionButton(
                      label: profession,
                      selected: isSelected,
                      borderRadius: 24,
                      minHeight: 42,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 10,
                      ),
                      onTap: () => _toggleProfession(profession),
                    );
                  }).toList(),
                ),
                if (showProfessionError)
                  _buildInlineError(
                    'Veuillez sélectionner au moins un métier.',
                  ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  alignment: Alignment.topCenter,
                  child: _isOtherSelected
                      ? Padding(
                          key: const ValueKey<String>('custom_profession_field'),
                          padding: const EdgeInsets.only(top: 14),
                          child: AuthTextField(
                            controller: _customProfessionController,
                            focusNode: _customProfessionFocusNode,
                            enabled: !_isSubmitting,
                            labelText: 'Précisez votre métier',
                            hintText: 'Quel métier exercez-vous ?',
                            prefixIcon: Icons.work_outline_rounded,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.next,
                            validator: (value) =>
                                FormValidators.customProfession(
                              value,
                              isRequired: _isOtherSelected,
                            ),
                            onChanged: (_) => _clearAuthError(),
                            onFieldSubmitted: (_) {
                              FocusScope.of(context)
                                  .requestFocus(_lastNameFocusNode);
                            },
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            )
          : const SizedBox.shrink(
              key: ValueKey<String>('particulier_no_professions'),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showProfessionError =
        _hasSubmittedOnce && _isArtisan && _selectedProfessions.isEmpty;
    final showGenderError = _hasSubmittedOnce && _selectedGender == null;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(
                      child: FixItLogo(
                        widthFactor: 0.36,
                        minWidth: 100,
                        maxWidth: 160,
                        maxHeight: 74,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Créer un compte',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.navyBlue,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // D. Photo de profil (obligatoire)
                    _buildProfileImagePicker(),
                    if (_hasSubmittedOnce && _profileImageBytes == null)
                      Center(
                        child: _buildInlineError(
                          'Veuillez ajouter une photo de profil.',
                        ),
                      ),
                    const SizedBox(height: 24),

                    // A. Type de compte
                    _buildSectionTitle('Type de compte'),
                    const SizedBox(height: 10),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: SelectionOptionButton(
                              label: AppConstants.roleArtisan,
                              icon: Icons.engineering_outlined,
                              selected: _selectedAccountType ==
                                  AppConstants.roleArtisan,
                              onTap: () =>
                                  _selectAccountType(AppConstants.roleArtisan),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SelectionOptionButton(
                              label: AppConstants.roleParticulier,
                              icon: Icons.person_outline_rounded,
                              selected: _selectedAccountType ==
                                  AppConstants.roleParticulier,
                              onTap: () => _selectAccountType(
                                AppConstants.roleParticulier,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // B. Votre travail (affiché dynamiquement uniquement pour Artisan)
                    _buildProfessionsSection(showProfessionError),

                    const SizedBox(height: 22),

                    // C. Sexe
                    _buildSectionTitle('Sexe'),
                    const SizedBox(height: 10),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: SelectionOptionButton(
                              label: AppConstants.genderMale,
                              icon: Icons.male_rounded,
                              selected:
                                  _selectedGender == AppConstants.genderMale,
                              onTap: () =>
                                  _selectGender(AppConstants.genderMale),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SelectionOptionButton(
                              label: AppConstants.genderFemale,
                              icon: Icons.female_rounded,
                              selected:
                                  _selectedGender == AppConstants.genderFemale,
                              onTap: () =>
                                  _selectGender(AppConstants.genderFemale),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showGenderError)
                      _buildInlineError('Veuillez sélectionner votre sexe.'),

                    const SizedBox(height: 24),

                    // E. Champs du formulaire
                    AuthTextField(
                      controller: _lastNameController,
                      focusNode: _lastNameFocusNode,
                      enabled: !_isSubmitting,
                      labelText: 'Nom',
                      hintText: 'Entrez votre nom',
                      prefixIcon: Icons.person_outline_rounded,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.lastName,
                      onChanged: (_) => _clearAuthError(),
                      onFieldSubmitted: (_) {
                        FocusScope.of(context).requestFocus(_firstNameFocusNode);
                      },
                    ),
                    const SizedBox(height: 14),
                    AuthTextField(
                      controller: _firstNameController,
                      focusNode: _firstNameFocusNode,
                      enabled: !_isSubmitting,
                      labelText: 'Prénom',
                      hintText: 'Entrez votre prénom',
                      prefixIcon: Icons.badge_outlined,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.firstName,
                      onChanged: (_) => _clearAuthError(),
                      onFieldSubmitted: (_) {
                        FocusScope.of(context).requestFocus(_emailFocusNode);
                      },
                    ),
                    const SizedBox(height: 14),
                    AuthTextField(
                      controller: _emailController,
                      focusNode: _emailFocusNode,
                      enabled: !_isSubmitting,
                      labelText: 'Email',
                      hintText: 'exemple@email.com',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.email,
                      onChanged: (_) => _clearAuthError(),
                      onFieldSubmitted: (_) {
                        FocusScope.of(context).requestFocus(_phoneFocusNode);
                      },
                    ),
                    const SizedBox(height: 14),
                    AuthTextField(
                      controller: _phoneController,
                      focusNode: _phoneFocusNode,
                      enabled: !_isSubmitting,
                      labelText: 'Téléphone',
                      hintText: '06 12 34 56 78',
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.phone,
                      onChanged: (_) => _clearAuthError(),
                      onFieldSubmitted: (_) {
                        FocusScope.of(context).requestFocus(_cinFocusNode);
                      },
                    ),
                    const SizedBox(height: 14),
                    AuthTextField(
                      controller: _cinController,
                      focusNode: _cinFocusNode,
                      enabled: !_isSubmitting,
                      labelText: 'CIN',
                      hintText: 'Ex. AB123456',
                      prefixIcon: Icons.credit_card_outlined,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.cin,
                      onChanged: (_) => _clearAuthError(),
                      onFieldSubmitted: (_) {
                        FocusScope.of(context).requestFocus(_cityFocusNode);
                      },
                    ),
                    const SizedBox(height: 14),
                    AuthTextField(
                      controller: _cityController,
                      focusNode: _cityFocusNode,
                      enabled: !_isSubmitting,
                      labelText: 'Ville',
                      hintText: 'Entrez votre ville',
                      prefixIcon: Icons.location_on_outlined,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.city,
                      onChanged: (_) => _clearAuthError(),
                      onFieldSubmitted: (_) {
                        FocusScope.of(context).requestFocus(_passwordFocusNode);
                      },
                    ),
                    const SizedBox(height: 14),
                    AuthTextField(
                      controller: _passwordController,
                      focusNode: _passwordFocusNode,
                      enabled: !_isSubmitting,
                      labelText: 'Mot de passe',
                      hintText: '8 caractères min. (lettre et chiffre)',
                      prefixIcon: Icons.lock_outline_rounded,
                      isPassword: true,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.password,
                      onChanged: (_) {
                        _clearAuthError();
                        if (_confirmPasswordController.text.isNotEmpty) {
                          _confirmPasswordFieldKey.currentState?.validate();
                        }
                      },
                      onFieldSubmitted: (_) {
                        FocusScope.of(context)
                            .requestFocus(_confirmPasswordFocusNode);
                      },
                    ),
                    const SizedBox(height: 14),
                    AuthTextField(
                      fieldKey: _confirmPasswordFieldKey,
                      controller: _confirmPasswordController,
                      focusNode: _confirmPasswordFocusNode,
                      enabled: !_isSubmitting,
                      labelText: 'Confirmer le mot de passe',
                      hintText: 'Confirmez votre mot de passe',
                      prefixIcon: Icons.lock_reset_outlined,
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      validator: (value) => FormValidators.confirmPassword(
                        value,
                        _passwordController.text,
                      ),
                      onChanged: (_) => _clearAuthError(),
                      onFieldSubmitted: (_) => _onSignUpPressed(),
                    ),
                    if (_authErrorMessage != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.errorColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.errorColor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          _authErrorMessage!,
                          style: const TextStyle(
                            color: AppTheme.errorColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 26),
                    PrimaryButton(
                      label: 'S\'inscrire',
                      isLoading: _isSubmitting,
                      onPressed: _onSignUpPressed,
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Vous avez déjà un compte ? ',
                          style: TextStyle(
                            color: AppTheme.mutedText,
                            fontSize: 14,
                          ),
                        ),
                        TextButton(
                          onPressed: _isSubmitting ? null : _navigateToLogin,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            minimumSize: const Size(44, 40),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Se connecter'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
