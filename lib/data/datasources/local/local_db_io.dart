import 'package:path_provider/path_provider.dart';

import 'isar_service.dart';

Future<void> initLocalDb() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    await IsarService.init(dir.path);
  } catch (_) {
    // Continue without persistent local DB (e.g. missing native libs).
  }
}
