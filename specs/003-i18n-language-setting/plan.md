# Implementation Plan: Localized UI Text and Language Setting

**Branch**: `003-i18n-language-setting` | **Date**: 2026-11-20 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/003-i18n-language-setting/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Move the 81 lines of user-visible Chinese text into a hand-written strings layer: an abstract
`AppStrings` class with `AppStringsZhHant` (default) and `AppStringsEn`, served through a
`LocalizationsDelegate` so `AppStrings.of(context)` follows `MaterialApp.locale`. Material's own texts
come from `GlobalMaterialLocalizations.delegates` of `material_ui`. The language is an `AppState` setting
(`AppLanguage`, stored under `language`, default `zh-Hant`, never taken from the device), chosen in a
dialog opened from a new watchlist app bar menu. Models lose their Chinese labels, `MarketDataException`
carries a kind and the raw detail, and screens render errors at build time. The language check drops the
allow list and gains a Dart-aware scanner (`tool/language_scan.dart`) that classifies CJK as comment,
text or code: only text (string literal content) in `lib/l10n/app_strings_zh_hant.dart` may contain CJK.
Tests read Chinese expectations from `AppStringsZhHant()`.

ARB files with `flutter gen-l10n` were evaluated and rejected: the generated code produces 2 analyzer
issues on this Flutter version (research Decision 1).

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50.0 (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`; no new packages (`GlobalMaterialLocalizations` comes from `material_ui`)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`; new key `language` (`String`, language tag)

**Testing**: `flutter test` via `scripts/test.sh` (including `test/tool/language_scan_test.dart`); `scripts/test_check_language.sh` (rewritten); `scripts/check.sh`

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: a language change rebuilds the visible page within one frame; no change to chart painting

**Constraints**: `.dart` files change only through Edit/Write; Traditional Chinese wording unchanged (FR-003); no analyzer exclusions or `// ignore:` (Constitution III)

**Wording changes (FR-003)**: none. Every Traditional Chinese text keeps its current wording; texts with values keep the same Chinese order through parameters (for example `pricesError(errorText(error))` gives the same text as today's prices banner, which appends `$error` to the Chinese prefix). Any change found necessary during implementation is added here first.

**Scale/Scope**: 10 files with tolerated text (8 in `lib/`, 2 in `test/`), about 60 strings; 4 new `lib/` files; 3 screens, 2 widgets, 2 models, 2 data files, `AppState`, `FinChartApp`; 1 new `tool/` script (about 150 lines) with its unit tests

**Language check cost**: one `dart` process per check run when `.dart` files contain CJK; estimated 1–2 seconds

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `003-i18n-language-setting`; Design Delta below is complete; design confirmed by the user before implementation | pass: full design confirmed by the user on 2026-11-21 (research Decisions 1–12, Design Delta, text inventory, implementation order, no Traditional Chinese wording changes). Confirmed earlier on 2026-11-20: hand-written `AppStrings` instead of ARB (Decision 1) and the Dart-aware language scan (Decisions 10, 12) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: `AppLanguage`, `AppStrings` helpers, `MarketDataException`, `SettingsStore` and `AppState` are unit-tested; key parity is enforced by the analyzer; the UI switch and persistence have widget tests (research Decision 11) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass (approved by the user on 2026-11-20): no file is excluded; CJK is allowed only in string literal content of `lib/l10n/app_strings_zh_hant.dart`, replacing the allow list (research Decisions 10, 12). Its comments and code stay checked, so the check is stricter than both the allow list and a file exclusion (81 tolerated lines in 10 files → text content of one resource). Assertions on Chinese text are rewritten to read the same text from `AppStringsZhHant()`, not loosened; assertions on `CvdConfig.label` / `ChartPane.label` move to `test/l10n/app_strings_test.dart` with the members they test |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | pass: no new packages (ARB/`gen-l10n` would have added `intl` and `flutter_localizations` as direct dependencies) |

Post-design re-check (after Phase 1): all gates pass; I was confirmed by the user on 2026-11-21.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md`, `specs/002-english-source-text/` (`data-model.md`,
`contracts/language-check.md`: the allow list), `specs/legacy/pane-order.md` (`ChartPane.label`),
`specs/legacy/volume-delta-cvd.md` (`CvdConfig.label`), `CLAUDE.md` ("Response Language",
"Implementation Conventions", "Roadmap")

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Screens and widgets hold Chinese literals; models provide Chinese display labels; no localization | New `lib/l10n/` strings layer used by every screen and widget; `FinChartApp` configures locale and delegates; new `AppLanguage` model | Added: `lib/models/app_language.dart`, `lib/l10n/app_strings.dart`, `lib/l10n/app_strings_zh_hant.dart`, `lib/l10n/app_strings_en.dart`. Changed: `lib/app.dart`, `lib/screens/watchlist_screen.dart`, `lib/screens/chart_screen.dart`, `lib/screens/symbol_search_screen.dart`, `lib/widgets/candle_chart.dart`, `lib/widgets/indicator_sheet.dart` |
| Flows | Startup: `AppState.load()` → `runApp`; errors become strings when caught | Startup also loads the language; new flow: menu → dialog → `setLanguage` → `MaterialApp` rebuild with the new locale; errors are kept as objects and rendered at build time | `lib/state/app_state.dart`, `lib/screens/*` |
| Classes | `ChartPane(label)`, `CvdConfig.label`, `MarketDataException(message)` | `ChartPane` without `label`; `CvdConfig` without `label`; `MarketDataException.network` / `.status` with `kind`, `detail`, `statusCode`; new `AppStrings` hierarchy and `_AppStringsDelegate`; `AppState.language` / `setLanguage`; `SettingsStore.loadLanguage` / `saveLanguage` | `lib/models/pane_order.dart`, `lib/models/cvd_config.dart`, `lib/data/market_repository.dart`, `lib/data/binance_repository.dart`, `lib/data/settings_store.dart`, `lib/state/app_state.dart` |
| Stored data | 9 keys (`watchlist` … `paneOrder`) | New key `language` (`zh-Hant` / `en`); missing or unknown → default | No migration; existing installs start in Traditional Chinese as before |
| Checks | Language check tolerates 81 lines through `scripts/language_allowlist.txt` | Allow list deleted; Dart files are scanned by kind (comment / text / code); only text in the text resource `lib/l10n/app_strings_zh_hant.dart` may contain CJK; the analyzer enforces key parity | Added: `tool/language_scan.dart`, `test/tool/language_scan_test.dart`. Removed: `scripts/language_allowlist.txt`. Changed: `scripts/check_language.sh`, `scripts/test_check_language.sh` |
| Tests | Assertions match Chinese literals (13 lines) | Chinese expectations from `AppStringsZhHant()`, English flows with English literals; new l10n, state and widget tests | Added: `test/l10n/app_strings_test.dart`. Changed: `test/widget/app_flow_test.dart`, `test/state/app_state_test.dart`, `test/data/binance_repository_test.dart` |
| Guidance | `CLAUDE.md` describes the allow list and plans ARB files | `CLAUDE.md` describes `AppStrings`, the new check scope, how to add a text | `CLAUDE.md`, `specs/architecture.md`, `specs/README.md` |

**Conflicts with the current design**:

- `CLAUDE.md` roadmap says "`flutter_localizations` + `intl` ARB files"; this plan uses hand-written
  `AppStrings` (research Decision 1). The roadmap entry is rewritten in this feature; the user confirmed the
  change on 2026-11-21.
- `specs/002-english-source-text/` describes the allow list as the mechanism until 003; that was its
  stated end, no conflict. The 002 documents stay as the historical record.
- `specs/legacy/pane-order.md` and `specs/legacy/volume-delta-cvd.md` mention the model labels; they are
  legacy records and stay unchanged; `specs/architecture.md` carries the current design.

**`specs/architecture.md` update required**: yes: Design Principles (strings layer row), Component
Diagram (`lib/l10n/`, `AppLanguage`), Main Flows (startup loads the language; new "Changing the
language" flow), Class Diagrams (`AppStrings` hierarchy, removed labels, `MarketDataException` fields),
Stored Data (`language`), Decision Log.

## Project Structure

### Documentation (this feature)

```text
specs/003-i18n-language-setting/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/language-selector.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # transition feature 2 of 3
└── format-comparison.md
```

### Source Code (repository root)

```text
lib/
├── app.dart                         # locale, supportedLocales, delegates, ListenableBuilder
├── l10n/                            # new
│   ├── app_strings.dart             # abstract AppStrings, helpers, delegate, appLocale()
│   ├── app_strings_zh_hant.dart     # Traditional Chinese texts (text resource: CJK only in string literals)
│   └── app_strings_en.dart          # English texts
├── models/
│   ├── app_language.dart            # new
│   ├── pane_order.dart              # label removed
│   └── cvd_config.dart              # label removed
├── data/
│   ├── market_repository.dart       # MarketDataException kind/detail/statusCode
│   ├── binance_repository.dart      # throws the new constructors
│   └── settings_store.dart          # language key
├── state/app_state.dart             # language, setLanguage
├── screens/                         # watchlist (menu + dialog), chart, symbol search
└── widgets/                         # candle_chart legends, indicator_sheet

tool/
└── language_scan.dart               # new: CJK scanner for Dart sources (comment / text / code)

test/
├── l10n/app_strings_test.dart       # new
├── tool/language_scan_test.dart     # new
├── data/binance_repository_test.dart
├── state/app_state_test.dart
└── widget/app_flow_test.dart

scripts/
├── check_language.sh                # allow list removed, runs tool/language_scan.dart
├── test_check_language.sh           # cases rewritten
└── language_allowlist.txt           # deleted
```

**Structure Decision**: one new directory, `lib/l10n/`, holding only the strings layer; `AppLanguage`
lives in `lib/models/` because `AppState` and `SettingsStore` use it without Flutter. The scanner lives in
`tool/` (the Dart convention for development scripts) so it is not part of the app; its test imports it
by relative path and runs with the rest of `flutter test`.

## Implementation Order

1. Foundation: `tool/language_scan.dart` with `test/tool/language_scan_test.dart` first, wired into
   `scripts/check_language.sh` with the text-resource rule (the allow list still applies to the other
   files); then `AppLanguage`, `AppStrings` (both languages, all texts), delegate and `appLocale()`, and
   `MarketDataException`, with `test/l10n/app_strings_test.dart` first. The scanner comes first because the
   Chinese strings file must pass the check from its creation.
2. US1: model labels, screens and widgets read from `AppStrings`; `FinChartApp`
   delegates with a fixed `zh-Hant` locale; Chinese assertions in tests switch to `AppStringsZhHant()`;
   one-time wording comparison against the baseline (research Decision 11).
3. US2: `SettingsStore` / `AppState` language, `FinChartApp` locale from state, menu and dialog, widget
   tests for switch, restart and chart page in English.
4. US3: delete the allow list and its rules from `scripts/check_language.sh`; rewrite
   `scripts/test_check_language.sh` for the final rules (resource text passes; resource comment, resource
   `${}` code, text in other files and a re-created allow list fail).
5. Documentation and handoff: `CLAUDE.md`, `specs/architecture.md`, `specs/README.md`,
   `format-comparison.md` verdict, `docs/SESSION_LOG.md`.

Every phase ends with `scripts/check.sh`. Until US3, the allow list entries of migrated lines become
stale and fail the check, so each US1 change removes its entries in the same step (entries may only be
removed, which is allowed).

## Complexity Tracking

No violations. The text-resource rule was approved by the user (Constitution III); the hand-written
scanner is extra code to maintain, chosen over `package:analyzer` (Constitution IV) and regular
expressions (unreliable), see research Decision 12.
