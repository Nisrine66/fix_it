import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Champ de saisie réutilisable pour les formulaires d'authentification.
class AuthTextField extends StatefulWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.prefixIcon,
    this.labelText,
    this.fieldKey,
    this.focusNode,
    this.isPassword = false,
    this.enabled = true,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.textCapitalization = TextCapitalization.none,
    this.scrollPadding = const EdgeInsets.only(bottom: 110),
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.maxLength,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final String hintText;
  final String? labelText;
  final GlobalKey<FormFieldState<String>>? fieldKey;
  final IconData prefixIcon;
  final FocusNode? focusNode;
  final bool isPassword;
  final bool enabled;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final EdgeInsets scrollPadding;
  final AutovalidateMode autovalidateMode;
  final int? maxLength;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  bool _obscureText = true;
  FocusNode? _internalFocusNode;
  bool _isFocused = false;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _effectiveFocusNode.addListener(_handleFocusChange);
    _isFocused = _effectiveFocusNode.hasFocus;
  }

  @override
  void didUpdateWidget(covariant AuthTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_handleFocusChange);
      if (widget.focusNode != null) {
        _internalFocusNode?.removeListener(_handleFocusChange);
        _internalFocusNode?.dispose();
        _internalFocusNode = null;
      }
      _effectiveFocusNode.addListener(_handleFocusChange);
      _isFocused = _effectiveFocusNode.hasFocus;
    }
  }

  void _handleFocusChange() {
    if (!mounted) return;
    final focused = _effectiveFocusNode.hasFocus;
    if (focused != _isFocused) {
      setState(() {
        _isFocused = focused;
      });
    }
  }

  @override
  void dispose() {
    _effectiveFocusNode.removeListener(_handleFocusChange);
    _internalFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final iconColor = _isFocused ? AppTheme.primaryOrange : AppTheme.navyBlue;

    return TextFormField(
      key: widget.fieldKey,
      controller: widget.controller,
      focusNode: _effectiveFocusNode,
      enabled: widget.enabled,
      obscureText: widget.isPassword && _obscureText,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      scrollPadding: widget.scrollPadding,
      autovalidateMode: widget.autovalidateMode,
      maxLength: widget.maxLength,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onFieldSubmitted,
      style: const TextStyle(
        color: AppTheme.navyBlue,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: widget.labelText,
        hintText: widget.hintText,
        counterText: '',
        errorMaxLines: 2,
        fillColor: _isFocused
            ? AppTheme.backgroundWhite
            : AppTheme.lightSurface,
        prefixIcon: TweenAnimationBuilder<Color?>(
          duration: const Duration(milliseconds: 180),
          tween: ColorTween(end: iconColor),
          builder: (_, animatedColor, _) {
            return Icon(
              widget.prefixIcon,
              color: animatedColor ?? iconColor,
              size: 21,
            );
          },
        ),
        suffixIcon: widget.isPassword
            ? IconButton(
                onPressed: () {
                  setState(() {
                    _obscureText = !_obscureText;
                  });
                },
                tooltip: _obscureText
                    ? 'Afficher le mot de passe'
                    : 'Masquer le mot de passe',
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: Icon(
                    _obscureText
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    key: ValueKey<bool>(_obscureText),
                    color: iconColor,
                    size: 21,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
