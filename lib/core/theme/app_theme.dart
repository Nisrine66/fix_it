import 'package:material_ui/material_ui.dart';

/// Thème global de l'application Fix it.
///
/// Permet de centraliser les couleurs, polices et styles réutilisés
/// dans toute l'application.
class AppTheme {
  const AppTheme._();

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
    );
  }
}
