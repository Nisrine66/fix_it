/// Validateurs centralisés en français pour les formulaires de Fix It.
class FormValidators {
  const FormValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _digitRegex = RegExp(r'\d');
  static final RegExp _letterRegex = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]');
  static final RegExp _nameAllowedRegex = RegExp(
    r"^[A-Za-zÀ-ÖØ-öø-ÿ\s'-]+$",
  );
  static final RegExp _phoneRegex = RegExp(r'^\+?\d{8,15}$');
  static final RegExp _cinRegex = RegExp(r'^[A-Za-z]{1,2}\d{5,7}$');

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Ce champ est obligatoire.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Veuillez saisir une adresse email valide.';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Ce champ est obligatoire.';
    }
    if (value.length < 8) {
      return 'Le mot de passe doit contenir au moins 8 caractères.';
    }
    if (!_letterRegex.hasMatch(value) || !_digitRegex.hasMatch(value)) {
      return 'Le mot de passe doit contenir au moins une lettre et un chiffre.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String originalPassword) {
    if (value == null || value.isEmpty) {
      return 'Ce champ est obligatoire.';
    }
    if (value != originalPassword) {
      return 'Les mots de passe ne correspondent pas.';
    }
    return null;
  }

  static String? lastName(String? value) {
    return _validatePersonName(
      value,
      digitsError: 'Le nom ne doit pas contenir de chiffres.',
      shortError: 'Le nom doit contenir au moins 2 caractères.',
      invalidError: 'Veuillez saisir un nom valide.',
    );
  }

  static String? firstName(String? value) {
    return _validatePersonName(
      value,
      digitsError: 'Le prénom ne doit pas contenir de chiffres.',
      shortError: 'Le prénom doit contenir au moins 2 caractères.',
      invalidError: 'Veuillez saisir un prénom valide.',
    );
  }

  static String? _validatePersonName(
    String? value, {
    required String digitsError,
    required String shortError,
    required String invalidError,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Ce champ est obligatoire.';
    }
    if (_digitRegex.hasMatch(trimmed)) {
      return digitsError;
    }
    if (trimmed.length < 2) {
      return shortError;
    }
    if (!_nameAllowedRegex.hasMatch(trimmed)) {
      return invalidError;
    }
    return null;
  }

  static String? phone(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Ce champ est obligatoire.';
    }
    final normalized = trimmed.replaceAll(RegExp(r'[\s().-]'), '');
    if (!_phoneRegex.hasMatch(normalized)) {
      return 'Veuillez saisir un numéro de téléphone valide.';
    }
    return null;
  }

  static String? cin(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Ce champ est obligatoire.';
    }
    final normalized = trimmed.replaceAll(RegExp(r'\s+'), '');
    if (!_cinRegex.hasMatch(normalized)) {
      return 'Veuillez saisir un numéro de CIN valide (ex. AB123456).';
    }
    return null;
  }

  static String? city(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Ce champ est obligatoire.';
    }
    if (_digitRegex.hasMatch(trimmed)) {
      return 'La ville ne doit pas contenir de chiffres.';
    }
    if (trimmed.length < 2 || !_nameAllowedRegex.hasMatch(trimmed)) {
      return 'Veuillez saisir une ville valide.';
    }
    return null;
  }

  static String? customProfession(String? value, {required bool isRequired}) {
    if (!isRequired) return null;
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Ce champ est obligatoire.';
    }
    if (trimmed.length < 2) {
      return 'Veuillez saisir un métier valide.';
    }
    return null;
  }
}
