# Localized UI Text and Language Setting (legacy design format)

- Date: 2026-11-20
- Branch: `003-i18n-language-setting`
- Status: Draft

> Transition period only (Constitution "Transition Period"). Written from the spec, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain
> authoritative for implementation.

## Background and Goals

The interface is Chinese only and its text is written into screens, widgets and two models. Feature 002
made the repository English-only except for 81 tolerated UI lines. This feature lets the user read the
app in Traditional Chinese (default) or English, chosen inside the app, and leaves Chinese only in one
translation file so the tolerated lines and their allow list disappear.

## Requirements and Constraints

- Functional: Traditional Chinese by default with today's wording; English as a second language; a
  language entry in the watchlist app bar menu; immediate switch; the choice survives restarts and web
  reloads; the device language is ignored.
- Non-functional: no layout overflow in English at phone width; no visible delay when switching.
- Constraints: analyzer 0 issues without exclusions or ignores; minimal dependencies; models and
  indicators stay free of Flutter; `.dart` files edited only with Edit/Write; settings follow the
  `AppState` → `SettingsStore` pattern with fallback to defaults.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | ARB files + `flutter gen-l10n` (`intl`) | Standard Flutter tooling, translator-friendly files, plural/select syntax | Generated code on this Flutter version still references the deprecated `flutter_localizations` Material delegates (analyzer issues); generated `.dart` written by a tool on the 9p mount; two direct dependencies |
| B | Hand-written abstract `AppStrings` with one subclass per language, served by a `LocalizationsDelegate` | No dependencies, no generation; missing text = analyzer error; values as typed parameters | No plural/select syntax (not needed today); translators edit Dart |
| C | `Map<String, String>` per language with `{name}` placeholders | Simple data files | Keys and placeholders checked only at runtime or by an extra test; custom interpolation code |

**Choice**: Option B, because it is the only one that meets "0 analyzer issues without ignores" and
"no new packages" together, and it turns the "same keys in both languages" rule into a compile error.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph app
    APP["FinChartApp"]:::changed
  end
  subgraph l10n
    STR["AppStrings (abstract)"]:::new
    ZH["AppStringsZhHant"]:::new
    EN["AppStringsEn"]:::new
    DEL["AppStrings delegate"]:::new
  end
  subgraph state
    ST["AppState"]:::changed
    SS["SettingsStore"]:::changed
    LANG["AppLanguage"]:::new
  end
  subgraph screens
    WL["WatchlistScreen (menu + language dialog)"]:::changed
    CS["ChartScreen"]:::changed
    SR["SymbolSearchScreen"]:::changed
  end
  subgraph widgets
    CC["CandleChart"]:::changed
    IS["IndicatorSheet"]:::changed
  end
  APP -- "locale from" --> ST
  APP -. "registers" .-> DEL
  DEL -. "creates" .-> ZH
  DEL -. "creates" .-> EN
  ST --> LANG
  ST --> SS
  WL -- "setLanguage" --> ST
  WL --> STR
  CS --> STR
  SR --> STR
  CC --> STR
  IS --> STR
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["App start"] --> B["AppState.load(): read 'language'"]
  B --> C{"Known tag?"}
  C -- yes --> D["Use stored language"]
  C -- no --> E["Use Traditional Chinese"]
  D --> F["MaterialApp locale"]
  E --> F
  G["User: app bar menu → Language → choice"] --> H{"Different from current?"}
  H -- no --> I["Close dialog"]
  H -- yes --> J["AppState.setLanguage → notify → save"]
  J --> K["FinChartApp rebuilds MaterialApp with new locale"]
  K --> L["Every page re-reads AppStrings.of(context)"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class AppStrings {
    <<abstract>>
    +String watchlistTitle
    +String symbolAlreadyInWatchlist(String symbol)
    +String paneName(ChartPane pane)
    +String cvdLabel(CvdReset reset)
    +String errorText(Object error)
    +of(BuildContext) AppStrings$
    +forLanguage(AppLanguage) AppStrings$
  }
  class AppStringsZhHant
  class AppStringsEn
  AppStrings <|-- AppStringsZhHant
  AppStrings <|-- AppStringsEn
  class AppLanguage {
    <<enumeration>>
    zhHant
    en
    +String tag
    +fromTag(String) AppLanguage$
  }
  class AppState {
    +AppLanguage language
    +setLanguage(AppLanguage) Future~bool~
  }
  class MarketDataException {
    +MarketDataErrorKind kind
    +String detail
    +int statusCode
  }
  AppState --> AppLanguage
  AppStrings ..> MarketDataException : formats
  AppStrings ..> AppLanguage : forLanguage
```

### Data and persistence

New key `language`, a string tag (`zh-Hant` or `en`). Missing or unknown values fall back to
Traditional Chinese; nothing else is migrated.

## Impact on Existing Code

- Every screen and widget with Chinese text reads from `AppStrings`.
- `ChartPane` and `CvdConfig` stop returning Chinese labels; the UI maps the enum values to texts.
- The Binance repository stops formatting user messages; its exception carries the error kind and raw
  detail, and the screens format it.
- Error and validation messages are stored as values and formatted in `build`, so they follow a later
  language change.
- Tests compare against the Chinese strings object instead of Chinese literals.
- The language check deletes the allow list and excludes the Chinese strings file.

## Test Plan

- Unit tests: `AppLanguage` tags; `AppStrings` helpers in both languages; exception kinds from the
  repository.
- State / persistence: default language, stored language restored, unknown value → default,
  `setLanguage` notifies and saves only on change.
- Widget flows: switch to English from the menu; restart keeps English; chart page and indicator sheet in
  English; existing flows pass with texts from the Chinese strings object.
- Checks: a Dart-aware scan tells comments, string content and code apart; unit tests for the scanner
  (nested comments, multi-line and raw strings, interpolation); language check cases: Chinese strings
  in the resource pass, Chinese comments or code in it fail, Chinese anywhere in other files fails, a
  re-created allow list fails.

### Language check design

Instead of excluding the Chinese strings file, the check reads Dart sources token by token: a small
scanner marks each Chinese character as comment, string content or code. In the resource file only string
content may be Chinese; everywhere else nothing may be. The scanner is plain Dart without packages and is
unit-tested; regular expressions were rejected (multi-line strings, interpolation) and the official
analyzer package was rejected as too large a dependency.

## Open Items

- None. Confirmed by the user on 2026-11-20: hand-written strings instead of ARB files, and the Dart-aware
  language check in place of a file exclusion.

## Decision Log

- 2026-11-20: hand-written strings (Option B) and the Dart-aware language check confirmed by the user.
- 2026-11-21: full design confirmed; implemented as designed. Deviations found during implementation:
  tests tap the back button through the current `MaterialLocalizations` (the test framework's
  `pageBack()` only knows the English tooltip); the MACD error range uses `MacdConfig.minPeriod` (1).
  No layout overflow at 360 px in English, so no English text had to be shortened.
