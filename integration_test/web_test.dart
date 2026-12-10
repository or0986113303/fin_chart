// Web entry of the integration run (014 research.md D2): every group that runs
// in the browser, in one build; the groups of the other platform are reported
// as not applicable. Run by scripts/integration_test.sh through flutter drive
// and test_driver/integration_test.dart, which prints the summary this entry
// reports (src/report.dart).
import 'package:integration_test/integration_test.dart';

import 'src/app_groups.dart';
import 'src/holder_groups.dart';
import 'src/icon_groups.dart';
import 'src/manifest.dart';
import 'src/market_groups.dart';
import 'src/notifier_groups.dart';
import 'src/onchain_groups.dart';
import 'src/report.dart';
import 'src/source_groups.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  reportSummaryAtEnd(binding, TestPlatform.web);
  notifierWebGroups();
  marketGroups();
  onchainGroups();
  iconGroups();
  bybitGroups();
  hyperliquidGroups();
  coinbaseGroups();
  holderGroups();
  appGroups();
}
