/// Constantes générales de l'application Fix It.
class AppConstants {
  const AppConstants._();

  static const String appName = 'Fix It';
  static const String logoAssetPath = 'assets/images/logo_fix-it.png';
  static const String logoAppBarAssetPath = 'assets/images/logo_prj.png';
  static const String logoFallbackAssetPath = 'assets/images/fix_it_logo.jpeg';
  static const String loginSubtitle =
      'Connectez-vous pour trouver des experts locaux';

  static const String roleArtisan = 'Artisan';
  static const String roleParticulier = 'Particulier';
  static const List<String> accountTypes = [
    roleArtisan,
    roleParticulier,
  ];

  static const String otherProfession = 'Autre';
  static const List<String> professions = [
    'Peintre',
    'Technicien en électroménager et climatisation',
    'Électricien',
    'Plombier',
    'Femme de ménage',
    otherProfession,
  ];

  static const String genderMale = 'Homme';
  static const String genderFemale = 'Femme';
  static const List<String> genders = [
    genderMale,
    genderFemale,
  ];
}
