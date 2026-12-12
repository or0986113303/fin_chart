/// The app's own version (030 research D2, D9; data-model.md "App version").
///
/// Release builds made by `scripts/release.sh publish` pass
/// `--dart-define=FIN_CHART_VERSION=<MAJOR.MINOR.PATCH>+<BUILD>`; every other build leaves it
/// empty and is a development build.
library;

/// The application name shown in the about dialog (a name, never translated).
const String appName = 'fin_chart';

/// The version injected at build time, or an empty string.
const String appVersionDefine = String.fromEnvironment('FIN_CHART_VERSION');

/// A released version: `MAJOR.MINOR.PATCH` and the build number.
class AppVersion {
  const AppVersion(this.version, this.build);

  /// `MAJOR.MINOR.PATCH`.
  final String version;

  /// The build number (Android version code), at least 1.
  final int build;

  @override
  bool operator ==(Object other) =>
      other is AppVersion && other.version == version && other.build == build;

  @override
  int get hashCode => Object.hash(version, build);

  @override
  String toString() => '$version+$build';
}

final RegExp _form = RegExp(
    r'^((?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*))\+([1-9][0-9]*)$');

/// The version of a `<version>+<build>` define, or null (a development build).
AppVersion? parseAppVersion(String text) {
  final m = _form.firstMatch(text);
  return m == null ? null : AppVersion(m[1]!, int.parse(m[2]!));
}
