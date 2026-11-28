// One integration test case. Every case runs as a widget test: in the browser
// the integration binding records (and reports to the driver) only widget
// tests, so a failing plain `test()` could go unreported there (found in
// 014 T027). The live binding runs on real time, so cases await real
// network and platform calls directly.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Registers [body] as an integration test case named [description].
void integrationTest(
  String description,
  FutureOr<void> Function() body, {
  Timeout? timeout,
}) {
  testWidgets(description, (tester) async => body(), timeout: timeout);
}
