// Host side of the web integration run: `flutter drive` starts the app in
// Chrome and this driver collects the results of integration_test/web_test.dart
// (014 contracts/integration-run.md "Test entries"). The browser's output does
// not reach the terminal, so the entry sends its summary lines as report data
// (integration_test/src/report.dart) and they are printed here, also when a
// test failed.
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
      responseDataCallback: _printSummary,
      writeResponseOnFailure: true,
    );

Future<void> _printSummary(Map<String, dynamic>? data) async {
  final lines = data?['summary'];
  if (lines is List<dynamic>) {
    for (final line in lines) {
      stdout.writeln(line);
    }
  }
}
