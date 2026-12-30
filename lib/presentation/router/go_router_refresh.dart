import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart' show GoRouter;

/// Notifies [GoRouter] to re-run redirects when auth state changes.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  /// Triggers GoRouter to re-run redirects.
  void refresh() => notifyListeners();

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
