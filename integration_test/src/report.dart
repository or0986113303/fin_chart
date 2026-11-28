// The web run's summary (014 data-model.md "Group result"): in the browser the
// test output does not reach `flutter drive`, so the results travel to the
// host driver (test_driver/integration_test.dart) as report data, which prints
// one line per test.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/common.dart';
import 'package:integration_test/integration_test.dart';

import 'manifest.dart';

/// The report data key of the summary lines.
const String summaryKey = 'summary';

/// After every test of the entry, puts one `[pass]` / `[FAIL]` line per
/// test and the `[n/a]` lines of [platform] into the binding's report data.
void reportSummaryAtEnd(
  IntegrationTestWidgetsFlutterBinding binding,
  TestPlatform platform,
) {
  tearDownAll(() {
    final lines = <String>[
      for (final MapEntry(key: name, value: result) in binding.results.entries)
        if (result is Failure)
          '[FAIL] ${platform.name} $name: ${_firstLine(result.details)}'
        else
          '[pass] ${platform.name} $name',
      ...notApplicableLines(platform),
    ];
    binding.reportData = {summaryKey: lines};
  });
}

/// The first line of a failure that says what went wrong: the exception
/// banner and its "The following ... was thrown" line are skipped.
String _firstLine(String? details) {
  final lines = (details ?? '').split('\n').map((l) => l.trim());
  return lines.firstWhere(
    (l) =>
        l.isNotEmpty && !l.startsWith('══') && !l.startsWith('The following '),
    orElse: () => 'see the log',
  );
}
