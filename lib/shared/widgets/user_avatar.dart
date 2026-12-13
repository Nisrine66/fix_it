import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Affiche la photo de profil circulaire d'un utilisateur depuis son URL Supabase,
/// avec une icône neutre `Icons.person_rounded` en secours (sans jamais afficher d'initiales).
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.url,
    this.radius = 24,
    this.backgroundColor = AppTheme.lightOrangeSurface,
    this.iconColor = AppTheme.primaryOrange,
  });

  final String? url;
  final double radius;
  final Color backgroundColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final cleanUrl = url?.trim();
    final hasPhoto = cleanUrl != null && cleanUrl.isNotEmpty;
    final diameter = radius * 2;

    Widget fallback() => Icon(
          Icons.person_rounded,
          color: iconColor,
          size: radius * 0.95,
        );

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: hasPhoto
          ? Image.network(
              cleanUrl,
              width: diameter,
              height: diameter,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Center(child: fallback()),
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Center(child: fallback());
              },
            )
          : Center(child: fallback()),
    );
  }
}
