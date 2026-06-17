import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_strings.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/settings_provider.dart';
import '../../../core/router/app_router.dart';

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
    } on PostgrestException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 48),
                Text(
                  AppStrings.onboardingTitle,
                  style: Theme.of(context).textTheme.displayLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Zvolte si uživatelské jméno (3–20 znaků, písmena, čísla, _)',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _usernameController,
                  decoration: const InputDecoration(
                    labelText: AppStrings.username,
                  ),
                  textCapitalization: TextCapitalization.none,
                  autocorrect: false,
                  validator: _validateUsername,
                  onFieldSubmitted: (_) => _complete(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const Spacer(),
                ElevatedButton(
                  onPressed: _isLoading ? null : _complete,
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(AppStrings.continueBtn),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
