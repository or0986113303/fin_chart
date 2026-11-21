/// The interface languages of the app, in the order the language dialog shows
/// them. The language follows only this in-app setting, never the device.
enum AppLanguage {
  zhHant('zh-Hant'),
  en('en');

  const AppLanguage(this.tag);

  /// BCP 47 language tag; also the stored value of the setting.
  final String tag;

  /// Used when no language has been chosen or the stored value is invalid.
  static const AppLanguage defaultLanguage = zhHant;

  /// The language with exactly [tag] (case-sensitive), or null.
  static AppLanguage? fromTag(String tag) {
    for (final language in values) {
      if (language.tag == tag) return language;
    }
    return null;
  }
}
