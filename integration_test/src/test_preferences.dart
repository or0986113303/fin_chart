// Settings isolation of the integration tests (014 research.md D12): the
// emulator is also the owner's debugging device, with the same application
// id, so the tests use their own preference prefix and never read or change
// the owner's data (default prefix `flutter.`).
import 'package:shared_preferences/shared_preferences.dart';

/// The preference prefix of the integration tests.
const String testPrefix = 'itest.';

bool _prefixSet = false;

/// Switches this process to [testPrefix] (once, before any other
/// `SharedPreferences.getInstance()`) and clears only the keys with that
/// prefix.
Future<SharedPreferences> useTestPreferences() async {
  if (!_prefixSet) {
    SharedPreferences.setPrefix(testPrefix);
    _prefixSet = true;
  }
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  return prefs;
}
