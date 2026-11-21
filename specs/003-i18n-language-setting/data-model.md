# Data Model: Localized UI Text and Language Setting

**Feature**: `003-i18n-language-setting` | **Date**: 2026-11-20 | **Plan**: [plan.md](plan.md)

## AppLanguage (`lib/models/app_language.dart`, new)

Enum of the supported interface languages. Pure Dart (no Flutter import).

| Field | Type | Values / rule |
| --- | --- | --- |
| `AppLanguage.tag` | `String` | BCP 47 tag: `zhHant` → `'zh-Hant'`, `en` → `'en'`; unique; the stored value |
| `AppLanguage.defaultLanguage` | `static const AppLanguage` | `zhHant` (FR-002) |
| `AppLanguage.fromTag(String tag)` | `static AppLanguage?` | exact, case-sensitive match on `tag`; `null` for anything else |

The order of `AppLanguage.values` (zhHant, en) is the order shown in the language dialog.
The language's own name is not a field: it is `AppStrings.languageName` of that language (research Decision 9).

## Language setting (stored)

| Key | Type | Content | Invalid or missing |
| --- | --- | --- | --- |
| `language` | `String` | `AppLanguage.tag` of the chosen language | `SettingsStore.loadLanguage()` returns `null`; `AppState` uses `AppLanguage.defaultLanguage` |

`AppState.language` (getter, default `AppLanguage.defaultLanguage`) and `AppState.setLanguage(AppLanguage)`:
returns `true`; unchanged value → no notification and no write; changed value → update →
`notifyListeners()` → `SettingsStore.saveLanguage()`. Every `AppLanguage` value is valid, so the method
never returns `false`; it keeps `Future<bool>` for consistency with the other mutators.

## AppStrings (`lib/l10n/`, new)

- `AppStrings` (abstract): one abstract getter per fixed text and one abstract method per text with values.
  Parameters are already-formatted `String`s or `int`s (the caller formats prices with `formatPrice()`),
  so the strings classes contain no formatting logic.
- `AppStringsZhHant`, `AppStringsEn`: `final class`es implementing every member. The analyzer rejects a
  missing member (FR-010).
- Concrete helpers on `AppStrings` (tested once for both languages):
  - `paneName(ChartPane)` → `panePrice` / `paneVolume` / `paneDelta` / `paneRsi` / `paneMacd`
  - `cvdLabel(CvdReset)` → `cvdLabelNone` / `cvdLabelDaily` / `cvdLabelWeekly`
  - `errorText(Object error)` → for `MarketDataException`: `networkError(detail)` or
    `serverError(statusCode, detail)`; otherwise `error.toString()`
- Static access: `AppStrings.of(BuildContext)`, `AppStrings.forLanguage(AppLanguage)`,
  `AppStrings.delegate`, `appLocale(AppLanguage)` → `Locale` (research Decision 2).

### Text inventory

The Chinese wording of every entry is the current text in the file named (FR-003). Names are final;
English wording may be polished during implementation as long as the tests are updated with it.

| Member | Values | English | Used in |
| --- | --- | --- | --- |
| `languageName` | | English (zh: its own name) | language dialog |
| `menuTooltip` | | Menu | watchlist |
| `language` | | Language | watchlist menu, dialog title |
| `watchlistTitle` | | Watchlist | watchlist |
| `refresh` | | Refresh | watchlist, chart |
| `addSymbol` | | Add symbol | watchlist |
| `remove` | | Remove | watchlist, indicator sheet |
| `retry` | | Retry | watchlist, chart |
| `pricesError(String detail)` | detail | Could not load prices: {detail} | watchlist |
| `emptyWatchlistHint` | | Tap "+" at the bottom right to add a symbol | watchlist |
| `symbolAlreadyInWatchlist(String symbol)` | symbol | {symbol} is already in the watchlist | watchlist |
| `searchHint` | | Enter a symbol, e.g. BTCUSDT | symbol search |
| `searchNoMatch` | | No matching symbol; press Enter to add the code as typed | symbol search |
| `indicators` | | Indicators | chart |
| `noData` | | No data | candle chart |
| `ohlcLegend(String open, String high, String low, String close)` | 4 prices | O {open}  H {high}  L {low}  C {close} | candle chart |
| `bandLegend(String label, String upper, String middle, String lower)` | label + 3 values | {label} U {upper}  M {middle}  L {lower} | candle chart |
| `networkError(String detail)` | detail | Cannot reach the market data server: {detail} | `errorText` |
| `serverError(int status, String detail)` | status, detail | Market data server responded {status}: {detail} | `errorText` |
| `panePrice` / `paneVolume` / `paneDelta` / `paneRsi` / `paneMacd` | | Price chart (candles) / Volume / Delta/CVD / RSI / MACD | `paneName` |
| `cvdLabelNone` / `cvdLabelDaily` / `cvdLabelWeekly` | | CVD / CVD (daily) / CVD (weekly) | `cvdLabel` |
| `paneOff(String pane)` | pane name | {pane} (off) | indicator sheet, pane order |
| `moveUp` / `moveDown` | | Move up / Move down | indicator sheet |
| `apply` / `applyMacd` | | Apply / Apply MACD settings | indicator sheet |
| `maSectionTitle` | | Moving averages | indicator sheet |
| `noIndicators` | | No indicators added | indicator sheet |
| `maPeriodLabel` | | Period (e.g. 50, 100, 200) | indicator sheet |
| `addMovingAverage` | | Add moving average | indicator sheet |
| `maPeriodError(int min, int max)` | range | Period must be an integer from {min} to {max} | indicator sheet |
| `maDuplicate` | | This moving average already exists | indicator sheet |
| `bollingerTitle` | | Bollinger Bands (price chart) | indicator sheet |
| `period` | | Period | indicator sheet |
| `bollingerMultiplier` | | Standard deviation multiplier | indicator sheet |
| `bollingerError(int min, int max, String minMultiplier, String maxMultiplier)` | ranges | Period must be {min}–{max}, multiplier {minMultiplier}–{maxMultiplier} | indicator sheet |
| `volumeTitle` | | Volume (sub-pane) | indicator sheet |
| `volumeMaPeriod` | | Volume moving average period | indicator sheet |
| `periodRangeError(int min, int max)` | range | Period must be {min}–{max} | indicator sheet (volume, RSI) |
| `deltaSectionTitle` | | Volume Delta/CVD (one sub-pane) | indicator sheet |
| `deltaHistogram` / `deltaHistogramHint` | | Delta histogram / Taker buy volume minus taker sell volume per candle | indicator sheet |
| `cvdLine` / `cvdLineHint` | | CVD line / Running sum of Delta, from the first loaded candle or each period (UTC) | indicator sheet |
| `cvdResetNone` / `cvdResetDaily` / `cvdResetWeekly` | | No reset / Daily / Weekly | indicator sheet |
| `rsiTitle` / `rsiPeriod` | | RSI (sub-pane) / RSI period | indicator sheet |
| `macdTitle` | | MACD (sub-pane) | indicator sheet |
| `macdFast` / `macdSlow` / `macdSignal` | | Fast / Slow / Signal | indicator sheet |
| `macdError(int min, int max)` | range | Periods must be {min}–{max} and fast below slow | indicator sheet |
| `paneOrderTitle` / `paneOrderHint` | | Chart order / Top to bottom; sub-panes that are off are hidden but keep their place | indicator sheet |

About 60 members. The final list is whatever the 81 tolerated lines need plus the four language menu texts;
the implementation adds any text found missing to both classes at once.

## MarketDataException (`lib/data/market_repository.dart`, changed)

| Field | Type | Rule |
| --- | --- | --- |
| `kind` | `MarketDataErrorKind` (`network`, `status`) | required |
| `detail` | `String` | network library message or server body, unmodified |
| `statusCode` | `int?` | set for `status`, `null` for `network` |

Constructors `MarketDataException.network(String detail)` and
`MarketDataException.status(int statusCode, String detail)`. `toString()` is English, for logs only.
The `message` field is removed.

## Removed members

| Member | Replacement |
| --- | --- |
| `ChartPane.label` (and the enum constructor argument) | `AppStrings.paneName(pane)` |
| `CvdConfig.label` | `AppStrings.cvdLabel(config.reset)`; `CvdConfig.toString()` uses `reset.name` |
| `MarketDataException.message` | `kind` / `detail` / `statusCode`, `AppStrings.errorText()` |
| `scripts/language_allowlist.txt` and its rules (002 `data-model.md`) | text-resource rule for `lib/l10n/app_strings_zh_hant.dart` (below) |

## Language scan (`tool/language_scan.dart`, new)

Pure Dart (`dart:io` only), run as `dart tool/language_scan.dart [--text-resource <path>]... <file>...`.

| Element | Type | Rule |
| --- | --- | --- |
| `CjkKind` | enum `comment`, `text`, `code` | `comment`: inside `//`, `///` or (nested) `/* */`; `text`: string literal content, including raw and multi-line strings, excluding `${ }` expressions; `code`: everything else, including identifiers and `${ }` expressions |
| `CjkHit.line` | `int` | 1-based line of the CJK character; one hit per line and kind (several characters of the same kind on one line are one hit) |
| `CjkHit.kind` | `CjkKind` | as above |
| `scanCjk(String source)` | `List<CjkHit>` | pure; ordered by line, then kind; an unterminated string or comment runs to the end of the file (the analyzer reports the syntax error) |
| CJK ranges | | U+3000–303F, U+3400–4DBF, U+4E00–9FFF, U+F900–FAFF, U+FF00–FFEF (same as `scripts/check_language.sh`), written as integer code points so the scanner file contains no CJK |
| Text resource | `--text-resource` path(s) | hits of kind `text` in these files are allowed; every other hit is reported |
| Output | stdout lines | `path:line: CJK in comment`, `path:line: CJK in code`, `path:line: CJK in text (allowed only in text resources)`; exit 0 = nothing reported, 1 = reported, 2 = usage or I/O error |

`scripts/check_language.sh` passes `--text-resource lib/l10n/app_strings_zh_hant.dart` (the single text
resource, defined once in the script) and every `.dart` file that `git grep` reports; non-Dart files with
CJK fail directly.
