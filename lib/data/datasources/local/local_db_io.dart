import 'package:gym_log/data/datasources/local/isar_service.dart';
import 'package:path_provider/path_provider.dart';

Future<void> initLocalDb() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    await IsarService.init(dir.path);
  } catch (_) {
    // Continue without persistent local DB (e.g. missing native libs).
  }
}
