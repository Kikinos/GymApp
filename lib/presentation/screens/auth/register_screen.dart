import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/errors/failures.dart';
import 'package:gym_log/core/utils/password_policy.dart';
import 'package:gym_log/domain/entities/app_user.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/widgets/password_checklist.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Registration screen.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  /// Uživatel už zkusil odeslat formulář — nesplněné požadavky na heslo
  /// se v checklistu zvýrazní červeně.
  bool _submitted = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_onPasswordChanged);
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordChanged);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Checklist se překresluje při každém znaku. Jakmile heslo vyhoví,
  /// zmizí i hláška o nesplněných požadavcích.
  void _onPasswordChanged() {
    setState(() {
      if (_error == AppStrings.errorPasswordRules &&
          unmetPasswordRules(_passwordController.text).isEmpty) {
        _error = null;
      }
    });
  }

  Future<void> _register() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _error = AppStrings.errorEmailRequired);
      return;
    }
    if (!looksLikeEmail(email)) {
      setState(() => _error = AppStrings.errorInvalidEmail);
      return;
    }
    if (_passwordController.text.isEmpty) {
      setState(() {
        _submitted = true;
        _error = AppStrings.errorPasswordRequired;
      });
      return;
    }
    if (unmetPasswordRules(_passwordController.text).isNotEmpty) {
      setState(() {
        _submitted = true;
        _error = AppStrings.errorPasswordRules;
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
      _info = null;
    });
    try {
      final result = await ref.read(authRepositoryProvider).signUpWithEmail(
            email: email,
            password: _passwordController.text,
          );

      if (!mounted) return;

      if (result == SignUpResult.confirmationRequired) {
        setState(() {
          _info = 'Účet je vytvořený. Zkontroluj e-mail a potvrď registraci, '
              'pak se přihlas.';
        });
        return;
      }

      context.go('/onboarding');
    } on Failure catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = AppStrings.errorGeneric);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.readableAccent(isDark);
    final muted = theme.colorScheme.onSurface;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 8, 26, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 440,
                  minHeight: constraints.maxHeight - 36,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppStrings.appName,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 4.6,
                        ),
                      ),
                      const SizedBox(height: 26),
                      const DotTitle(AppStrings.registerHeadline, fontSize: 50),
                      const SizedBox(height: 18),
                      Text(
                        AppStrings.registerSubtitle,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 15,
                          height: 1.5,
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 40),
                      TextField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: AppStrings.email,
                          floatingLabelBehavior: FloatingLabelBehavior.never,
                        ),
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordController,
                        decoration: InputDecoration(
                          labelText: AppStrings.password,
                          floatingLabelBehavior: FloatingLabelBehavior.never,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              size: 20,
                            ),
                            tooltip: _obscurePassword
                                ? AppStrings.showPassword
                                : AppStrings.hidePassword,
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        onSubmitted: (_) => _register(),
                      ),
                      const SizedBox(height: 12),
                      PasswordChecklist(
                        password: _passwordController.text,
                        highlightUnmet: _submitted,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _error!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      if (_info != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _info!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => context.go('/login'),
                          child: const Text(AppStrings.goToLogin),
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 58,
                        child: ElevatedButton(
                          onPressed:
                              _isLoading || _info != null ? null : _register,
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onPrimary,
                                  ),
                                )
                              : Text(AppStrings.register.toUpperCase()),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            AppStrings.hasAccount,
                            style: TextStyle(color: muted),
                          ),
                          TextButton(
                            onPressed: () => context.go('/login'),
                            style: TextButton.styleFrom(
                              foregroundColor: accent,
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: const Text(AppStrings.login),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
