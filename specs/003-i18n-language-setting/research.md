# Research: Localized UI Text and Language Setting

**Feature**: `003-i18n-language-setting` | **Date**: 2026-11-20 | **Plan**: [plan.md](plan.md)

## Decision 1: Hand-written `AppStrings` classes instead of ARB files and `flutter gen-l10n`

- **Decision**: Interface texts live in Dart: an abstract class `AppStrings` (`lib/l10n/app_strings.dart`)
  declares one getter or method per text, and `AppStringsZhHant` / `AppStringsEn` implement it
  (`lib/l10n/app_strings_zh_hant.dart`, `lib/l10n/app_strings_en.dart`). A small
  `LocalizationsDelegate<AppStrings>` makes `AppStrings.of(context)` follow `MaterialApp.locale`.
  Material's own texts (back button tooltip, dialogs, text field menus) come from
  `GlobalMaterialLocalizations.delegates` of `material_ui`.
- **Rationale**:
  - A spike on 2026-11-20 (Flutter 3.50.0, `material_ui` 1.11.1) ran `flutter gen-l10n` on a two-message
    ARB pair. The generated `app_localizations.dart` references `GlobalMaterialLocalizations` and
    `GlobalCupertinoLocalizations` from `flutter_localizations`, which are deprecated since the Material
    library moved to `material_ui`; `flutter analyze` reports 2 `deprecated_member_use` issues in the
    generated file. Getting back to 0 issues would need an `analysis_options.yaml` exclusion or an
    `// ignore_for_file:` header, both forbidden by Constitution III.
  - Key parity (FR-010) becomes a compile-time guarantee: a text missing in one language is a missing
    override, an analyzer error, so the full check fails without an extra test.
  - Values are method parameters (`symbolAlreadyInWatchlist(String symbol)`), and each language
    interpolates them in its own order (FR-008).
  - No generated files: nothing written by a tool into `lib/` on the 9p mount (the CLAUDE.md rule
    about the analysis server not seeing Bash-written `.dart` files), and nothing to regenerate before
    `flutter analyze --no-pub`.
  - No new packages (Constitution IV): `material_ui` already provides `GlobalMaterialLocalizations`.
- **Upstream status (checked 2026-11-20)**: the replacement classes exist (`GlobalMaterialLocalizations`
  in `material_ui`, `GlobalCupertinoLocalizations` in `cupertino_ui`), and this plan uses them. The gap is
  the `gen-l10n` template (`packages/flutter_tools/lib/src/localizations/gen_l10n_templates.dart` in
  Flutter 3.50.0), which always imports `flutter_localizations` and emits the deprecated delegates, with
  no option to change it. Reported upstream as flutter/flutter#196770 and #191072; the Flutter 3.50
  migration docs (flutter/website#14111, #14100) recommend the `// ignore_for_file` header as a stopgap
  until flutter/flutter#194500 reaches stable, and warn that the generated delegate list can fail at
  runtime for non-English locales.
- **Later migration to ARB**: `AppStrings` member names follow ARB key style (lower camel case, values as
  named parameters), so once `gen-l10n` supports `material_ui`, a move to ARB mostly replaces
  `AppStrings.of(context)` with the generated class; the decision can be revisited then (user's choice
  on 2026-11-20: hand-written `AppStrings` now).
- **Alternatives considered**:
  - ARB + `flutter gen-l10n` (the roadmap wording in `CLAUDE.md`): rejected for the analyzer issues
    above; it would also add `intl` and `flutter_localizations` as direct dependencies and need a
    regeneration step in `scripts/analyze.sh`.
  - ARB + `gen-l10n` with `--header '// ignore_for_file: deprecated_member_use'`: rejected, it is an
    `// ignore:` (Constitution III).
  - Wait for the upstream fix before doing this feature: rejected, no date.
  - A third-party package (`easy_localization`, `slang`): rejected, new dependencies for a two-language,
    ~60-text app (Constitution IV).
  - Maps of key → text per language: rejected, keys would be strings, so a typo or missing key is a
    runtime error instead of an analyzer error, and values would need a custom placeholder syntax.

## Decision 2: Locale `zh-Hant` with Traditional Chinese Material texts

- **Decision**: `AppLanguage.zhHant` maps to `Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')`
  and `AppLanguage.en` to `Locale('en')`. `MaterialApp.supportedLocales` lists exactly these two.
- **Rationale**: `GlobalMaterialLocalizations` in `material_ui` has `MaterialLocalizationZhHant`
  (checked in the package source), so Material's built-in texts are Traditional Chinese too; plain
  `Locale('zh')` would select Simplified Chinese Material texts.
- **Alternatives considered**: `zh_TW` (region instead of script): rejected, the script is what matters
  and it is what the setting means; `Locale('zh')`: rejected, see above.

## Decision 3: The language follows only the in-app setting

- **Decision**: `MaterialApp.locale` is always set from `AppState.language`; no
  `localeResolutionCallback` and no device locale lookup. Default `AppLanguage.zhHant`.
- **Rationale**: FR-002, FR-007 and the agreement from feature 001 ("default Traditional Chinese, applies
  inside the app only"). With an explicit supported `locale`, Flutter never consults the device locales.
- **Alternatives considered**: "follow system" as a third choice: rejected, out of scope (spec
  Assumptions).

## Decision 4: Display labels are resolved in the UI, not in the models

- **Decision**: Remove the Chinese display labels from models: `ChartPane` loses its `label` field and
  `CvdConfig` its `label` getter. `AppStrings` provides `paneName(ChartPane)` and `cvdLabel(CvdReset)`
  (concrete methods on the abstract class that switch over the enum and return abstract texts).
  Labels that are pure indicator abbreviations (`MA50`, `BB(20, 2)`, `RSI(14)`, `MACD(12, 26, 9)`,
  `Delta`) stay in the models, unchanged (FR-009).
- **Rationale**: models stay free of Flutter and of the current language (Constitution II); the `switch`
  over a closed enum makes the analyzer point out a new pane or reset mode without a text.
- **Alternatives considered**: pass `AppStrings` into model getters (`label(strings)`): rejected, mixes
  UI language into models and their tests; keep Chinese labels as fallbacks: rejected, FR-011.

## Decision 5: `MarketDataException` carries a kind and the raw detail

- **Decision**: `MarketDataException` gets a `kind` (`MarketDataErrorKind.network` or `.status`), a
  `detail` (the network library message or the server body) and a nullable `statusCode`. It has no
  user-facing message; `toString()` is an English developer description. Screens keep the caught error
  object and build the text in `build()` with `AppStrings.errorText(Object error)`.
- **Rationale**: the data layer has no `BuildContext` and must not know the language; storing the
  object (not a formatted string) lets an error already on screen switch language on the next build;
  the server detail is shown as received (spec Edge Cases).
- **Alternatives considered**: translate in the repository with a global current language: rejected,
  hidden global state, untestable; keep Chinese in the exception: rejected, FR-011.

## Decision 6: The indicator sheet stores validation errors as values, not strings

- **Decision**: `_IndicatorSheetState` stores which error is active (an enum for moving averages:
  invalid period / duplicate; booleans for volume, RSI, MACD and Bollinger Bands) and builds the
  message in `build()` from `AppStrings` with the config limits (`IndicatorConfig.minPeriod` and so on).
- **Rationale**: a message created in `setState` would stay in the old language; values also make the
  limits single-sourced.

## Decision 7: Language setting storage

- **Decision**: `SettingsStore` key `language`, a `String` with the language tag (`zh-Hant`, `en`).
  `loadLanguage()` returns `null` for a missing or unknown value; `AppState.load()` then uses
  `AppLanguage.defaultLanguage`. `AppState.setLanguage()` follows the mutator pattern (no-op returning
  `true` when unchanged; otherwise update → `notifyListeners()` → save).
- **Rationale**: same pattern and fallback rules as every other setting (CLAUDE.md "AppState mutators").
  Tags rather than enum names keep the stored value meaningful if the enum is renamed.

## Decision 8: `MaterialApp` rebuilds from `AppState`

- **Decision**: `FinChartApp.build` wraps `MaterialApp` in `ListenableBuilder(listenable: state)` and sets
  `locale`, `supportedLocales` and `localizationsDelegates`.
- **Rationale**: no extra notifier; rebuilding `MaterialApp` keeps the `Navigator` and its routes (the
  initial routes are generated once), so the open page and its state survive a language change (FR-005).
  The cost of rebuilding on other settings changes is negligible (widgets below rebuild only when their
  dependencies change).
- **Alternatives considered**: a separate `ValueNotifier<AppLanguage>`: rejected, a second notification
  path for one value.

## Decision 9: Language selector

- **Decision**: The watchlist app bar gets a `PopupMenuButton` (`Key('app-menu')`) with one entry,
  "Language" (`Key('menu-language')`), which opens a dialog listing both languages
  (`Key('language-zh-Hant')`, `Key('language-en')`), each with its own name
  (`AppStrings.forLanguage(lang).languageName`) and a check mark on the current one.
- **Rationale**: FR-004; a menu leaves room for later entries; reading each name from its own language's
  strings keeps the Chinese name in the Chinese file only (FR-011).
- **Alternatives considered**: list languages directly in the popup menu: workable, but mixes a setting's
  values with future menu actions; a settings page: more than the spec asks.

## Decision 10: Language check without the allow list

- **Decision**: Delete `scripts/language_allowlist.txt` and the allow list validation in
  `scripts/check_language.sh`. No file is excluded as a whole: `lib/l10n/app_strings_zh_hant.dart` is a
  **text resource**, in which CJK is allowed only inside string literal content; its comments and code are
  checked like every other file (Decision 12). Rewrite `scripts/test_check_language.sh` for the new rules.
- **Rationale**: FR-011, FR-012, FR-016. 81 tolerated lines in 10 files become one rule for one file, and
  that rule is narrower than an exclusion: a Chinese comment or identifier in the resource still fails.
  Approved by the user on 2026-11-20 (Constitution III).
- **Alternatives considered**: exclude the whole resource file: rejected by the user, comments and code
  in it would go unchecked; keep a line-level allow list for the resource: rejected, every translation edit
  would need an allow list edit and the user's approval.

## Decision 11: Tests contain no Chinese

- **Decision**: Tests that check Chinese interface text read the expected text from `AppStringsZhHant()`
  (for example `find.text(zh.watchlistTitle)`); English flows assert English literals. A new
  `test/l10n/app_strings_test.dart` covers `paneName`, `cvdLabel`, `errorText`, value placement and
  `AppLanguage` tags; state tests cover persistence and fallback; widget tests cover the switch, the
  restart and a chart page in English.
- **Rationale**: FR-013; English literals pin the new English wording, while zh assertions prove that the
  UI uses the strings object.
- **Verification of unchanged Chinese wording (SC-002)**: during implementation, a throwaway script under
  `.dev/` compares the 81 lines of the allow list baseline (saved before it is deleted) with the
  rendered Chinese strings; this is a one-time migration check, not a permanent test.

## Decision 12: Dart-aware language scan (comments, text, code)

- **Decision**: A small hand-written lexical scanner, `tool/language_scan.dart` (pure Dart, `dart:io`
  only), classifies every CJK character of a Dart source as **comment**, **text** (string literal content)
  or **code**. `scripts/check_language.sh` still finds candidate files with `git grep`; for `.dart`
  candidates it runs `dart tool/language_scan.dart --text-resource lib/l10n/app_strings_zh_hant.dart
  <files>`, which reports every hit except text in a text resource. Non-Dart candidates fail on any CJK
  line, as today.
- **Scanner rules** (Dart lexical grammar, no parsing):
  - `//` and `///` to the end of the line; `/* ... */` with nesting (Dart block comments nest).
  - Strings: `'...'`, `"..."`, `'''...'''`, `"""..."""` (multi-line), with backslash escapes; raw
    strings `r'...'` (no escapes, no interpolation); adjacent strings are separate literals.
  - Interpolation: `$identifier` and `${ ... }`; the expression inside `${ }` is code and may contain
    nested strings and braces, tracked with a stack.
  - Everything else is code (identifiers, keywords, operators).
  - The scan is a pure function, `List<CjkHit> scanCjk(String source)` with `CjkHit(line, kind)`;
    `main()` only reads files, applies the text-resource rule and prints
    `path:line: CJK in comment|text|code` lines; exit code 1 when anything is reported, 2 for usage or
    I/O errors.
- **Rationale**: the user asked the check to tell comments, resource text and code apart. A lexer is
  enough because only token boundaries matter; it needs no package (Constitution IV), and as a pure
  function it is unit-tested with `flutter test` (Constitution II): `test/tool/language_scan_test.dart`.
  Classifying hits in every Dart file also gives better failure messages everywhere.
- **Cost**: one `dart` process per check run, only when `git grep` finds CJK in `.dart` files (on a clean
  tree: the resource file only); estimated 1–2 seconds.
- **Alternatives considered**:
  - `package:analyzer` tokens: most precise, but a large new dev dependency for a token-level question
    (Constitution IV).
  - A fixed format for the resource checked with regular expressions: breaks on multi-line strings,
    trailing comments and `${}` interpolation.
  - Python scanner inside `scripts/check_language.sh`: same logic, but tested only through throwaway
    repositories instead of unit tests, and a second language for Dart's grammar.
- **Generalization**: rules are per text-resource kind; if the project later moves to ARB files, a JSON
  rule (CJK only in values of keys not starting with `@`) can be added the same way.
