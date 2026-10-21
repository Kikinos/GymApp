import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/router/app_router.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/error_view.dart';
import '../../widgets/section_header.dart';

/// Onboarding screen for username setup.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _usernameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _error;

  static final _usernameRegex = RegExp(r'^[a-zA-Z0-9_]{3,20}$');

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  String? _validateUsername(String? value) {
    final username = value?.trim() ?? '';
    if (username.length < 3) {
      return 'Uživatelské jméno musí mít alespoň 3 znaky.';
    }
    if (username.length > 20) {
      return 'Uživatelské jméno může mít maximálně 20 znaků.';
    }
    if (!_usernameRegex.hasMatch(username)) {
      return 'Použijte pouze písmena, čísla a podtržítko.';
    }
    return null;
  }

  Future<void> _complete() async {
    if (!_formKey.currentState!.validate()) return;

    final username = _usernameController.text.trim();

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final user = ref.read(currentUserProvider);
      if (user == null) {
        setState(() => _error =
            'Nejste přihlášeni. Přihlaste se nebo potvrďte e-mail z registrace.');
        return;
      }

      final repo = ref.read(profileRepositoryProvider);
      final available =
          await repo.isUsernameAvailable(username, userId: user.id);
      if (!available) {
        setState(() => _error = 'Toto jméno je již obsazeno.');
        return;
      }

      await repo.updateUsername(userId: user.id, username: username);
      ref.invalidate(profileProvider);
      ref.invalidate(onboardingRequiredProvider);
      if (mounted) {
        GoRouter.of(context).refresh();
      }
    } catch (e, st) {
      // Dřív se ukazoval syrový text výjimky (SocketException, PostgrestException…).
      developer.log('onboarding failed', error: e, stackTrace: st);
      setState(() => _error = ErrorView.messageFor(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        // Posouvání + minimální výška: s vysunutou klávesnicí se obsah dřív
        // nevešel a přetekl přes spodní okraj.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 44, 26, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 440,
                  minHeight: constraints.maxHeight - 72,
                ),
                child: IntrinsicHeight(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'GYMLOG',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.readableAccent(isDark),
                            fontWeight: FontWeight.w700,
                            letterSpacing: 4.6,
                          ),
                        ),
                        const SizedBox(height: 26),
                        const DotTitle(AppStrings.onboardingHeadline,
                            fontSize: 44),
                        const SizedBox(height: 16),
                        Text(
                          AppStrings.onboardingSubtitle,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: 40),
                        TextFormField(
                          controller: _usernameController,
                          decoration: const InputDecoration(
                            labelText: AppStrings.username,
                            floatingLabelBehavior: FloatingLabelBehavior.never,
                          ),
                          textCapitalization: TextCapitalization.none,
                          autocorrect: false,
                          maxLength: 20,
                          validator: _validateUsername,
                          onFieldSubmitted: (_) => _complete(),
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
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 58,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _complete,
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.onPrimary,
                                    ),
                                  )
                                : Text(AppStrings.continueBtn.toUpperCase()),
                          ),
                        ),
                      ],
                    ),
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
