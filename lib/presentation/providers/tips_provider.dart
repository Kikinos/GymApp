import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';

/// Jednorázová nápověda „sérii odebereš přejetím doleva“ v tréninku.
///
/// Gesto přejetí není nikde vidět, takže na něj uživatelé sami nepřišli.
/// Tip se ukazuje, dokud ho uživatel nezavře nebo gesto sám nepoužije;
/// pak se už nikdy neukáže (uloženo v SharedPreferences).
class SwipeTipNotifier extends StateNotifier<bool> {
  SwipeTipNotifier(this._ref) : super(false) {
    _load();
  }

  static const _key = 'tip_swipe_remove_set_seen';

  final Ref _ref;

  Future<void> _load() async {
    try {
      final prefs = await _ref.read(sharedPreferencesProvider.future);
      if (mounted) state = !(prefs.getBool(_key) ?? false);
    } catch (_) {
      // Bez úložiště se tip prostě neukáže.
    }
  }

  /// Skryje tip natrvalo.
  Future<void> dismiss() async {
    if (!state) return;
    state = false;
    try {
      final prefs = await _ref.read(sharedPreferencesProvider.future);
      await prefs.setBool(_key, true);
    } catch (_) {}
  }
}

/// true = tip se má zobrazit.
final swipeTipProvider = StateNotifierProvider<SwipeTipNotifier, bool>(
  SwipeTipNotifier.new,
);
