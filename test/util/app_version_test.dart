// The app's own version (030 research D2, D9; data-model.md "App version"): injected at
// release build time as `<version>+<build>`, absent in every other build.
import 'package:fin_chart/util/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a release define gives the version and the build', () {
    expect(parseAppVersion('0.2.0+2'), const AppVersion('0.2.0', 2));
    expect(parseAppVersion('1.10.3+42'), const AppVersion('1.10.3', 42));
  });

  test('an empty or unreadable define is a development build', () {
    for (final text in [
      '',
      '0.2.0',
      '0.2+2',
      '0.2.0+',
      '0.2.0+0',
      '0.2.0+x',
      '0.2.0+02',
      'v0.2.0+2',
      '00.2.0+2',
      '0.2.0+2+3',
      ' 0.2.0+2',
    ]) {
      expect(parseAppVersion(text), isNull, reason: text);
    }
  });

  test('builds made by flutter test carry no version', () {
    expect(appVersionDefine, isEmpty);
    expect(parseAppVersion(appVersionDefine), isNull);
  });

  test('the application name', () {
    expect(appName, 'fin_chart');
  });
}
