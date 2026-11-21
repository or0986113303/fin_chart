# Contract: Language Selector and Localized UI

**Feature**: `003-i18n-language-setting`

The UI contract that widget tests rely on. Keys are stable identifiers; texts come from `AppStrings`.

## Watchlist app bar menu

| Element | Key | Text | Behavior |
| --- | --- | --- | --- |
| Menu button | `Key('app-menu')` | tooltip `menuTooltip` | opens the popup menu |
| Language entry | `Key('menu-language')` | `language` | closes the menu and opens the language dialog |
| Language dialog | `Key('language-dialog')` | title `language` | lists `AppLanguage.values` in order |
| Language option | `Key('language-<tag>')`, e.g. `Key('language-zh-Hant')`, `Key('language-en')` | `AppStrings.forLanguage(lang).languageName` | a check icon marks the current language; tapping calls `AppState.setLanguage(lang)` and closes the dialog |

## Localization in `FinChartApp`

- `locale`: `appLocale(state.language)`, rebuilt when `AppState` notifies.
- `supportedLocales`: `AppLanguage.values.map(appLocale)`.
- `localizationsDelegates`: `AppStrings.delegate` followed by `GlobalMaterialLocalizations.delegates`
  (from `material_ui`).
- The device or browser locale has no effect (FR-007).
- Changing the language keeps the navigation stack and screen state (FR-005).

## Text rules

- Every user-visible text is `AppStrings.of(context).<member>`; no user-visible string literal remains
  in `lib/` outside `lib/l10n/` (symbols, numbers, `—`, intervals and indicator abbreviations excepted,
  FR-009).
- Errors are kept as objects and rendered with `AppStrings.errorText(error)` at build time.

## Language check

| Input | Result |
| --- | --- |
| CJK in a string literal of `lib/l10n/app_strings_zh_hant.dart` (also multi-line or raw) | passes |
| CJK in a comment of `lib/l10n/app_strings_zh_hant.dart` | fails: `path:line: CJK in comment` |
| CJK in code of `lib/l10n/app_strings_zh_hant.dart`, including inside `${ }` of a string | fails: `path:line: CJK in code` |
| CJK in a string literal of any other `.dart` file (e.g. `lib/l10n/app_strings_en.dart`, a screen, a test) | fails: `path:line: CJK in text (allowed only in text resources)` |
| CJK in a comment or code of any other `.dart` file | fails with its kind |
| CJK in any non-Dart file outside the exclusions | fails: `path:line:` with the line |
| `scripts/language_allowlist.txt` (if re-created with CJK) | fails, it is no longer excluded |

Exclusions after this feature (unchanged from 002 minus the allow list): `.specify/scripts/`,
`.specify/extensions/`, `.claude/skills/speckit-*`, `dev_config/claude/skills/speckit-*`.
Text resources: `lib/l10n/app_strings_zh_hant.dart`.
Success output: `[language] No CJK text outside text resources (text resources: lib/l10n/app_strings_zh_hant.dart; excluded: ...).`
The scanner's own interface is in [data-model.md](../data-model.md) ("Language scan").
