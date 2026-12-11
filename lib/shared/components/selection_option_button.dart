import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Bouton sélectionnable arrondi utilisé pour le type de compte, les métiers et le sexe.
class SelectionOptionButton extends StatelessWidget {
  const SelectionOptionButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.borderRadius = 14,
    this.minHeight = 50,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final double borderRadius;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final backgroundColor =
        selected ? AppTheme.primaryOrange : AppTheme.lightSurface;
    final borderColor =
        selected ? AppTheme.primaryOrange : AppTheme.lightGrayBorder;
    final foregroundColor =
        selected ? AppTheme.backgroundWhite : AppTheme.navyBlue;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          constraints: BoxConstraints(minHeight: minHeight),
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor, width: 1.2),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppTheme.primaryOrange.withValues(alpha: 0.24),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 19, color: foregroundColor),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
