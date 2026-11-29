---

description: "Tasks for 017: icons for coins and market sources"
---

# Tasks: Icons for Coins and Market Sources

**Input**: Design documents from `/specs/017-market-sources-icons/`

**Prerequisites**: plan.md, spec.md, research.md (D1–D14), data-model.md, contracts/coin-icons.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow); one Edit / Write per
  Dart file per message, definitions before their uses

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- A phase that adds or changes a wrapper also ends with `scripts/integration_test.sh` (emulator and
  headless Chrome); the merge hook runs it again before every merge into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Fix the icon source details, add the package and the bundled source icon

- [X] T001 Confirm the web3icons package on jsDelivr (owner-accepted service, research D1): the latest
  `@web3icons/core` version, the token SVG path (`dist/svgs/tokens/branded/<TICKER>.svg` or the actual one), that
  `BTC`, `ETH` and `KAS` exist, that an unknown ticker answers 404, the `access-control-allow-origin` header, and
  whether the set has a Binance exchange icon; record the pinned version and path in research.md D1 / D8 and the
  contract table in specs/017-market-sources-icons/contracts/coin-icons.md (requests only to `cdn.jsdelivr.net`,
  saved responses in `.dev/`)
- [X] T002 Add `flutter_svg` to pubspec.yaml (reason: research D2, Constitution IV), declare the asset
  `assets/sources/binance.svg` (from web3icons per T001, or the lettered fallback of research D8 when the set lacks it)
  and add the web3icons MIT licence text as `assets/licenses/web3icons.txt`; run `flutter pub get` through the scripts
  and confirm the `flutter_svg` call of research D11 (`vg.loadPicture(SvgStringLoader(svg), null)`) exists in the
  locked version (update D11 if it differs)
- [X] T003 Run `scripts/check.sh` (lock report must list only `flutter_svg` and its dependencies)

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Pure models and texts every story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T004 [P] Unit tests in test/models/market_source_test.dart: `listingOf()` returns (binance, spot) for any
  symbol, `MarketSource.binance` id / displayName / iconAsset (data-model.md `MarketSource.id`, `.displayName`,
  `.iconAsset`); `coinOf()` (`BTCUSDT` → `BTC`, `1000PEPEUSDT` → `1000PEPE`, no quote suffix → null);
  `badgeLetters()` (coin or symbol, first 3 user-perceived characters, upper case, emoji counts once);
  `badgeColor()` the same for the same key across calls, from `IndicatorConfig.palette`, FNV-1a values pinned for
  two keys (data-model.md "Coin of a symbol")
- [X] T005 Create lib/models/market_source.dart, pure Dart (no Flutter import): `MarketSource` with
  data-model.md `MarketSource.id`, `MarketSource.displayName`, `MarketSource.iconAsset`; `MarketKind` with the values
  of data-model.md `MarketKind` (`spot`, `perpetual`); data-model.md `listingOf()`; `coinOf()`, `badgeLetters()`,
  `badgeColor()` and `fnv1a32()` per data-model.md "Coin of a symbol" (`coinOf`, `badgeLetters`, `badgeColor`);
  `badgeColor()` returns the ARGB `int` of `IndicatorConfig.palette` (research D5, D6)
- [X] T006 [P] Move the contrast rule to lib/util/contrast.dart as `textColorOn(Color fill)` (black or white by
  luminance, research D6); `CandleChartPainter.labelTextOn()` in lib/widgets/candle_chart.dart delegates to it
  (existing tests in test/widget/drawing_stroke_test.dart unchanged); unit test in test/util/contrast_test.dart
- [X] T007 [P] Tests in test/l10n/ for `marketKind(MarketKind)` and `sourceAndKind()` placement in both languages
  (Traditional Chinese expectations from `AppStringsZhHant()`), then add the members `marketKindSpot`,
  `marketKindPerpetual`, `sourceAndKind(source, kind)` and the helper `marketKind()` to lib/l10n/app_strings.dart,
  lib/l10n/app_strings_zh_hant.dart, lib/l10n/app_strings_en.dart (contract "Texts"; data-model.md "Texts")
- [X] T008 Run `scripts/check.sh`

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Recognise coins by their icon (Priority: P1) 🎯 MVP

**Goal**: every watchlist row, search result and the chart page show the coin icon or the fallback badge; icons are
downloaded once, stored, never awaited.

**Independent Test**: watchlist with BTCUSDT, ETHUSDT and an unknown coin with `FakeCoinIconRepository`: BTC and ETH
show icons, the unknown coin a badge of the same size; a second app start without the fake service answering shows
the stored icons; the real service is exercised by the integration group `icons`.

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T009 [P] [US1] test/support/fake_coin_icon_repository.dart: `FakeCoinIconRepository` with settable icons per
  coin, 404 coins, errors, gates (to hold downloads), request log (`requests`, `running` count)
- [X] T010 [P] [US1] Store tests in test/data/settings_store_test.dart: `coinIcon.<COIN>` and `coinIconMisses` round
  trips, unreadable / wrong version / not SVG → absent or empty, a success removes the miss, a throwing write returns
  `false` (a `SharedPreferences` stub whose `setString` throws) (data-model.md "Stored data"; research D12)
- [X] T011 [P] [US1] Repository tests in test/data/coin_icon_repository_test.dart with `http` `MockClient`: the pinned
  URL per coin, 200 → the SVG out of the module, 404 → null, a 200 that is not an icon module → null, other status and
  network errors → `MarketDataException`; `isSvg()`; `svgFromModule()` on the recorded BTC module (fixture in
  test/data/fixtures/), escapes, a source map line, missing export, extra code, unterminated literal, unknown escape
  (data-model.md `CoinIconRepository.fetchIcon`, `isSvg`, `svgFromModule`)
- [X] T012 [US1] Feed tests in test/state/coin_icon_feed_test.dart (testWidgets clock, injectable `now` and
  `canRender`): `stateOf()` loading before `ensure`; stored icon → ready without a request; one request per coin however
  many `ensure` calls; at most 4 downloads running; 404, error, not SVG, > 32 KB and `canRender` false → missing and
  a stored miss; a stored miss younger than 24 h → no request, older → one request; a failing store write keeps the
  icon ready (or the coin missing) for the run without retrying the write; one notification per change; dispose while
  a download runs (data-model.md `CoinIconFeed.ensure` steps 1–5, `CoinIconState`; research D4, D11, D12); the
  default `canRender` without injection: a valid SVG → true, a malformed SVG and one with an unsupported root → false
  (research D10, D11)
- [X] T013 [P] [US1] Widget tests in test/widget/coin_avatar_test.dart: badge in every non-ready state with
  `badgeLetters()` / `badgeColor()` and `textColorOn()` text; the icon when ready; the size never changes between
  states; an SVG that fails to draw falls back to the badge; badge letters and the picture are not in semantics
  (research D13; contract "UI")
- [X] T014 [US1] Flow tests in test/widget/app_flow_test.dart: watchlist rows (`avatar-<SYMBOL>`) and search results
  (`search-avatar-<SYMBOL>`) show the badge, then the icon after the fake answers, without moving the row title;
  the chart page title shows the avatar and the symbol `Text` (existing finders unchanged); offline restart shows stored
  icons; each row's semantics read the symbol once; `LicenseRegistry.licenses` contains the web3icons notice
  (research D1, D10)
- [X] T015 [P] [US1] Timing tests in test/widget/watchlist_icons_perf_test.dart, 200 symbols, each case against the same
  list with the feed absent: building and scrolling at most 1 ms more per row shown, live updates within 10 % (budget
  changed with the owner's approval on 2026-11-29, research D10): (a) build and scroll with ready icons, every row has
  an avatar, one request per coin (SC-001, SC-003); (b) five rounds of 200 live price updates
  (`FakeRepository.enableLive()`) (SC-001); (c) with every icon stored and a fake service that fails every request
  (offline, SC-002)

### Implementation for User Story 1

- [X] T016 [US1] Coin icon keys in lib/data/settings_store.dart: `loadCoinIcon()` / `saveCoinIcon()` for
  data-model.md Stored data `coinIcon.<COIN>` (value `{"v":1,"svg":...}`, unreadable / wrong version / not SVG →
  absent) and `loadCoinIconMisses()` / `saveCoinIconMisses()` for data-model.md Stored data `coinIconMisses` (value
  `{"v":1,"<COIN>":<ms>}`, unreadable → empty); both saves return `Future<bool>` per data-model.md
  `saveCoinIcon()` / `saveCoinIconMisses()`, writes wrapped in try / catch (research D3, D12)
- [X] T017 [US1] lib/data/coin_icon_repository.dart: data-model.md `CoinIconRepository.fetchIcon` (SVG text, null on
  404, `MarketDataException` otherwise), `JsDelivrCoinIconRepository({http.Client?})` with the pinned URL of T001,
  data-model.md `svgFromModule` and data-model.md `isSvg` (`<svg` root element)
- [X] T018 [US1] lib/state/coin_icon_feed.dart: `CoinIconState` (sealed), `CoinIconFeed` with the queue (4 parallel,
  one per coin), 32 KB limit, `canRender` default via `flutter_svg` (research D11), miss times, store-write failure
  handling, disposed flag after every `await` (data-model.md `CoinIconFeed`; research D4)
- [X] T019 [US1] lib/widgets/coin_avatar.dart: `CoinAvatar(symbol, size, feed)`: calls `feed.ensure(coin)` in
  `initState` / `didUpdateWidget`, listens to the feed, `SvgPicture.string` with `errorBuilder` → badge, badge
  widget, fixed `SizedBox`, `ExcludeSemantics` around picture and badge (research D6, D9, D13)
- [X] T020 [US1] lib/app.dart: `FinChartApp` creates and owns one `CoinIconFeed` (optional `coinIcons` repository
  parameter; none means badges only, like `onChain`, so tests never reach the network; lib/main.dart passes
  `JsDelivrCoinIconRepository`), disposes it, passes it to the screens; register the web3icons licence with
  `LicenseRegistry.addLicense` once per run (`addAppLicenses()`, research D1)
- [X] T021 [US1] Use `CoinAvatar` as `leading` in lib/screens/watchlist_screen.dart (40 px, key `avatar-<SYMBOL>`) and
  lib/screens/symbol_search_screen.dart (32 px, key `search-avatar-<SYMBOL>`); feed passed through constructors
  (contract "UI")
- [X] T022 [US1] Chart page title in lib/screens/chart_screen.dart: `CoinAvatar` (28 px) before the symbol `Text`
- [X] T023 [US1] Integration group `icons` in integration_test/src/icon_groups.dart (device and web): BTC downloads
  and passes `isSvg()` and the default `canRender`, an unknown ticker is a miss (null), the web run proves cross-origin
  access; negative control as in the other groups; register it in integration_test/src/manifest.dart,
  integration_test/device_test.dart and integration_test/web_test.dart; add `JsDelivrCoinIconRepository HTTP` to the
  wrapper table of specs/014-integration-tests/data-model.md (test/tool/integration_manifest_test.dart compares them)
- [X] T024 [US1] Run `scripts/check.sh`, then `scripts/integration_test.sh` (real services; the owner accepted the
  service in research D1)

**Checkpoint**: User Story 1 is fully functional and testable independently

---

## Phase 4: User Story 2 - See the source and market on the chart page (Priority: P1)

**Goal**: the chart page title names the source (icon and name as is) and the translated market kind.

**Independent Test**: BTCUSDT chart in both languages shows `chart-source` = `sourceAndKind('Binance', kind)`; a
language switch changes only the kind; the screen reader reads symbol, source and kind once.

### Tests for User Story 2

- [X] T025 [US2] Flow tests in test/widget/app_flow_test.dart: `chart-source` text in Traditional Chinese
  (`AppStringsZhHant()`) and English (`Binance · Spot`), language switch, the Binance source icon in the title, one
  merged semantics label `"<SYMBOL>, Binance, <kind>"` (contract "UI"; spec US2 scenarios 1–3)

### Implementation for User Story 2

- [X] T026 [US2] lib/screens/chart_screen.dart: title = avatar + column (symbol `Text`, `chart-source` line with the
  source icon from `listingOf(symbol).source.iconAsset` via `SvgPicture.asset`), wrapped in `MergeSemantics` /
  `Semantics(label: ...)` (research D9, D13)
- [X] T027 [US2] Run `scripts/check.sh`

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - See the source with every symbol (Priority: P2)

**Goal**: the source icon overlaid on the bottom-right of every avatar in the watchlist and search.

**Independent Test**: each row and result shows the source mark at 40 % of the avatar size with a ring in the
scaffold background colour; the row text starts where it did; the screen reader reads "Binance".

### Tests for User Story 3

- [X] T028 [P] [US3] Widget tests in test/widget/coin_avatar_test.dart: the overlay's size (40 % of the avatar) and
  position (bottom-right inside the avatar box), the ring colour = scaffold background, present on the badge and the
  icon alike, avatar semantics label `Binance` only (contract "UI"; spec US3 scenario 1)
- [X] T029 [US3] Flow tests in test/widget/app_flow_test.dart: rows and search results carry the overlay; the row
  title's left edge is the same with and without the overlay (spec US3 scenarios 1–2)

### Implementation for User Story 3

- [X] T030 [US3] lib/widgets/coin_avatar.dart: `showSource` overlay (`Stack`, ring, `SvgPicture.asset` of
  `listingOf(symbol).source.iconAsset`), `Semantics(label: source.displayName)`; enabled in the watchlist and search,
  off in the chart title (which shows the source in its own line)
- [X] T031 [US3] Run `scripts/check.sh`

**Checkpoint**: all user stories independently functional

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T032 Update `specs/architecture.md` as listed in plan.md Design Delta (component diagram, flow "Showing a coin
  icon", class diagrams, Stored Data, Decision Log 017) and add 017 to `specs/README.md`
- [X] T033 Dual design documents: update `format-comparison.md` with what the implementation actually changed
  (Implementation Scope, Effort, Verdict) and the Decision Log of `legacy-design.md`
- [X] T034 Update `CLAUDE.md`: Architecture lines (market_source, coin_icon_repository, coin_icon_feed, coin_avatar,
  util/contrast, tests), Market Data (the icon CDN and pinned version), Implementation Conventions (icons never
  awaited, feed passed through constructors), integration group `icons`, Roadmap
- [X] T035 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [X] T036 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no dependencies; T001 before T002 (the pinned path and the source asset)
- **Foundational (Phase 2)**: depends on Setup; blocks all user stories
- **US1 (Phase 3)**: depends on Foundational
- **US2 (Phase 4)**: depends on Foundational and T022 (the chart title avatar); can follow US1 directly
- **US3 (Phase 5)**: depends on T019 (`CoinAvatar`)
- **Documentation (Phase 6)**: after all stories

### Within Each User Story

- Tests written and failing before implementation
- Store (T016) and repository (T017) before the feed (T018), the feed before the avatar (T019), the avatar before
  the screens (T021, T022)

### Parallel Opportunities

- Phase 2: T004, T006, T007 touch different files
- Phase 3: T009, T010, T011, T013, T015 touch different files; T016 and T017 can be done in either order
- Phase 5: T028 alongside T029

---

## Parallel Example: User Story 1

```text
T009 FakeCoinIconRepository          (test/support/fake_coin_icon_repository.dart)
T010 store tests                     (test/data/settings_store_test.dart)
T011 repository tests                (test/data/coin_icon_repository_test.dart)
T013 avatar widget tests             (test/widget/coin_avatar_test.dart)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1 Setup, Phase 2 Foundational
2. Phase 3: US1 (icons everywhere, stored, integration group)
3. **STOP and VALIDATE**: report to the user

### Incremental Delivery

1. Setup + Foundational → foundation ready
2. US1 → test → report
3. US2 (chart source line) → test → report
4. US3 (source overlay) → test → report
5. Documentation and handoff

---

## Notes

- [P] tasks = different files, no dependencies
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- The alerts screen is unchanged (research D14)
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
