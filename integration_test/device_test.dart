// Android entry of the integration run (014 research.md D2): every group that
// runs on the device, in one build; the groups of the other platform are
// reported as not applicable. Run by scripts/integration_test.sh.
import 'package:integration_test/integration_test.dart';

import 'src/app_groups.dart';
import 'src/icon_groups.dart';
import 'src/manifest.dart';
import 'src/market_groups.dart';
import 'src/notifier_groups.dart';
import 'src/onchain_groups.dart';
import 'src/source_groups.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  printNotApplicable(TestPlatform.device);
  notifierDeviceGroups();
  marketGroups();
  onchainGroups();
  iconGroups();
  bybitGroups();
  hyperliquidGroups();
  coinbaseGroups();
  appGroups();
}
