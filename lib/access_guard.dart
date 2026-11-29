import 'api/scanner_api.dart';
import 'config.dart';

Future<bool> isScannerAccessValid() async {
  final localUntil = await loadAccessUnlockedUntil();
  if (localUntil != null && localUntil.isAfter(DateTime.now())) {
    return true;
  }
  final token = await loadDeviceToken();
  if (token == null) return false;
  try {
    final base = await loadBookingBaseUrl();
    final session = await ScannerApi(base).session(token);
    if (session.unlocked) {
      await saveAccessUnlockedUntil(session.unlockedUntil);
      return true;
    }
    await clearAccessSession();
    return false;
  } catch (_) {
    return localUntil != null && localUntil.isAfter(DateTime.now());
  }
}