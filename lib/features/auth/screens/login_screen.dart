import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/auth_error_mapper.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validators.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/auth_text_field.dart';
import '../../../shared/widgets/fix_it_logo.dart';
import '../../../shared/widgets/primary_button.dart';

/// Page de connexion de l'application Fix It.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.authService,
  });

  final AuthService? authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  late final AuthService _defaultAuthService = AuthService();

  AuthService get _authService => widget.authService ?? _defaultAuthService;

  bool _isSubmitting = false;
  String? _authErrorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  void _clearAuthError() {
    if (_authErrorMessage != null) {
      setState(() {
        _authErrorMessage = null;
      });
    }
  }

  Future<void> _onLoginPressed() async {
    FocusScope.of(context).unfocus();
    _clearAuthError();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final result = await _authService.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;

      final fullName =
          '${result.utilisateur.prenom} ${result.utilisateur.nom}'.trim();
      final targetRoute = AppRoutes.homeRouteForRole(result.utilisateur.role);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pushNamedAndRemoveUntil(
        targetRoute,
        (_) => false,
      );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              fullName.isNotEmpty
                  ? 'Connexion réussie. Bienvenue $fullName (${result.utilisateur.role}).'
                  : 'Connexion réussie.',
            ),
            backgroundColor: AppTheme.navyBlue,
          ),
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
  }

  Future<void> _onForgotPasswordPressed() async {
    final emailError = FormValidators.email(_emailController.text);
    if (emailError != null) {
      FocusScope.of(context).requestFocus(_emailFocusNode);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Veuillez d\'abord saisir votre adresse email valide.',
            ),
            backgroundColor: AppTheme.navyBlue,
          ),
        );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _authErrorMessage = null;
    });

    try {
      await _authService.sendPasswordResetEmail(_emailController.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Un email de réinitialisation vient d\'être envoyé.',
            ),
            backgroundColor: AppTheme.navyBlue,
          ),
        );
    } on AppAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _authErrorMessage = error.message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _navigateToSignUp() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamed(AppRoutes.signup);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      (constraints.maxHeight - 48).clamp(0, double.infinity),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(
                            child: FixItLogo(
                              widthFactor: 0.48,
                              minWidth: 130,
                              maxWidth: 200,
                              maxHeight: 96,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            AppConstants.loginSubtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.mutedText,
                              fontSize: 15,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 32),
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
                              FocusScope.of(context)
                                  .requestFocus(_passwordFocusNode);
                            },
                          ),
                          const SizedBox(height: 16),
                          AuthTextField(
                            controller: _passwordController,
                            focusNode: _passwordFocusNode,
                            enabled: !_isSubmitting,
                            labelText: 'Mot de passe',
                            hintText: 'Votre mot de passe',
                            prefixIcon: Icons.lock_outline_rounded,
                            isPassword: true,
                            textInputAction: TextInputAction.done,
                            validator: FormValidators.password,
                            onChanged: (_) => _clearAuthError(),
                            onFieldSubmitted: (_) => _onLoginPressed(),
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : _onForgotPasswordPressed,
                              child: const Text('Mot de passe oublié ?'),
                            ),
                          ),
                          if (_authErrorMessage != null) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.errorColor.withValues(
                                  alpha: 0.08,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppTheme.errorColor.withValues(
                                    alpha: 0.35,
                                  ),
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
                          const SizedBox(height: 14),
                          PrimaryButton(
                            label: 'Se connecter',
                            isLoading: _isSubmitting,
                            onPressed: _onLoginPressed,
                          ),
                          const SizedBox(height: 28),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Vous n\'avez pas de compte ? ',
                                style: TextStyle(
                                  color: AppTheme.mutedText,
                                  fontSize: 14,
                                ),
                              ),
                              TextButton(
                                onPressed:
                                    _isSubmitting ? null : _navigateToSignUp,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 8,
                                  ),
                                  minimumSize: const Size(44, 40),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('S\'inscrire'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
