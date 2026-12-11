import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';

/// Affiche l'image du logo Fix It depuis les assets de manière responsive.
class FixItLogo extends StatelessWidget {
  const FixItLogo({
    super.key,
    this.widthFactor = 0.45,
    this.minWidth = 120,
    this.maxWidth = 200,
    this.maxHeight = 96,
  });

  final double widthFactor;
  final double minWidth;
  final double maxWidth;
  final double maxHeight;

  Widget _buildMissingAssetNotice() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.lightSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.lightGrayBorder),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.image_outlined,
            color: AppTheme.mutedText,
            size: 20,
          ),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              AppConstants.logoAssetPath,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppTheme.mutedText,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final targetWidth = (screenWidth * widthFactor).clamp(minWidth, maxWidth);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: targetWidth,
        maxHeight: maxHeight,
      ),
      child: Image.asset(
        AppConstants.logoAssetPath,
        fit: BoxFit.contain,
        semanticLabel: AppConstants.appName,
        errorBuilder: (_, _, _) => Image.asset(
          AppConstants.logoFallbackAssetPath,
          fit: BoxFit.contain,
          semanticLabel: AppConstants.appName,
          errorBuilder: (_, _, _) => _buildMissingAssetNotice(),
        ),
      ),
    );
  }
}
