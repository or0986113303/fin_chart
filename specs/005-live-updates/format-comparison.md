# Format Comparison: Live Updates

- Feature: `specs/005-live-updates/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/live-updates.md`,
  `quickstart.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Transition feature: 4 (the transition period's three features are complete; the owner decided on
  2026-11-21 to keep writing both formats, see the constitution's Sync Impact Report)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Live newest candle, indicators follow (FR-001, FR-003) | found | found | |
| Finished candle kept, next appended (FR-002) | found (merge rule) | found (flow: same / later / earlier) | |
| View, zoom and crosshair kept on live data (FR-004) | found (`follow` rules incl. crosshair index) | found (counter option B; crosshair not detailed) | legacy does not say how the crosshair stays on its candle |
| Previous symbol / interval never shown (FR-005) | found (request id + filter) | found (flow: "still the current request?") | |
| Watchlist live, follows additions / removals (FR-006) | found (`setSymbols`, reconnect on set change) | found (`setSymbols`) | legacy leaves the subscription change mechanism open |
| Refresh keeps live updates (FR-007) | found | found (test plan) | |
| Not-live sign within 10 s, waits ≤ 30 s (FR-008) | found (1, 2, 4, 8, 16, 30 s) | found (≤ 30 s, sequence not given) | |
| Fill missed candles without gaps (FR-009) | found (stream before fetch, buffer); catch-up after a quiet replacement added after `/speckit-analyze` (`LiveResumed`) | found (held messages); same gap, revised after the analysis | both designs first caught up only when the status returned to live |
| Older updates ignored (FR-010) | found | found | |
| Android and Web (FR-011) | found (package choice) | found (constraint, package unnamed) | |
| Swappable source, none without live (FR-012) | found (`Stream.empty()`) | found (Option A as fallback; mechanism unnamed) | |
| Network-free tests (FR-013) | found (fake controllers, `testWidgets` clock) | found (test plan; timing approach unnamed) | |
| No new setting (FR-014) | found | found | |
| Empty area ≤ half width, drag / zoom stop (FR-015) | found | found (flow) | |
| Only grid lines in the empty area (FR-016) | found (painter already draws full-width lines) | found | |
| Crosshair selects nothing there (FR-017) | found | found (flow) | |
| Empty area kept on new candle (FR-018) | found | missing | legacy says "aligned stays aligned" only |
| Loads reset the empty area, catch-up does not (FR-019) | found | found (test plan: interval switch resets) | catch-up case implicit in legacy |
| Quiet connection / half-open socket | found (60 s silent retry, no status flicker; added to spec) | found as an open item | same gap raised by both; Spec Kit decided it |
| Chart under the indicator sheet | found (stays live, research Decision 9) | found as an open item | |
| Watchlist paused under the chart | found (`ModalRoute.isCurrentOf`) | found (impact; mechanism unnamed) | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Transport | WebSocket, `web_socket` (dart-lang) | WebSocket (package unnamed); REST polling as rejected option | partly | legacy weighed polling, Spec Kit did not list it |
| Where the live logic lives | `CandleFeed` / `PriceFeed` in `lib/state/` | page controllers (`CandleFeed` / `PriceFeed`) | no | |
| Reconnect | `LiveConnection` with injected connect, fixed backoff list, `LiveResumed` after every reconnect | `LiveConnection` (details open); catch-up on every reconnect after the revision | partly | |
| Binance streams | combined URL, `kline` + `miniTicker`, reconnect on set change | per-symbol kline named; watchlist stream unnamed; all-market feed rejected | partly | |
| View reset | `viewResetCount` | a counter (option B) | no | |
| Keeping the view | anchor by the newest candle's time (`follow`) | "aligned stays aligned, scrolled-back keeps its candles" | partly | legacy names the outcome, not the rule |
| Empty area | negative offset to `-visible / 2` | negative offset (option A) | no | |
| Testing time | `testWidgets` fake clock, no `fake_async` | not decided | yes | |

Alternatives considered: Spec Kit: 2–3 per decision over 12 decisions in `research.md` vs Legacy: 3
option tables (3 + 2 + 2 options).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/data/market_repository.dart` | yes | yes | yes (event types, `watch*`) |
| `lib/data/binance_repository.dart` | yes | yes | yes (`watch*`, `streamBaseUrl`, `connect`) |
| `lib/data/binance_stream.dart` | yes | yes (parsers, no file name) | yes (new) |
| `lib/data/live_connection.dart` | yes | yes | yes (new; also `connectWebSocket()`) |
| `lib/data/candle_merge.dart` | yes | yes (component) | yes (new) |
| `lib/state/candle_feed.dart` | yes | yes | yes (new) |
| `lib/state/price_feed.dart` | yes | yes | yes (new) |
| `lib/widgets/chart_viewport.dart` | yes | yes | yes (new) |
| `lib/widgets/candle_chart.dart` | yes | yes | yes |
| `lib/screens/chart_screen.dart` | yes | yes | yes (rewritten around the feed) |
| `lib/screens/watchlist_screen.dart` | yes | yes | yes (rewritten around the feed) |
| `lib/l10n/*` | yes | yes | yes (one getter, three files) |
| `pubspec.yaml` / `pubspec.lock` | yes | yes | yes (`web_socket` only) |
| `test/widget/app_flow_test.dart` | yes | yes | yes (four new groups) |
| `test/support/fake_repository.dart` | yes | yes (after the revision: "shared test support file") | yes (new; call log, gates, `candleAt()` added beyond the plan) |
| new test files (6) | yes (named) | yes (by topic) | yes (6 new, plus cases in `binance_repository_test.dart` and `app_strings_test.dart`) |
| `specs/architecture.md`, `CLAUDE.md` | yes | yes | yes (also `specs/README.md`) |

Diagrams: the legacy document has a flow for the empty-area clamping and the crosshair, which the Spec
Kit documents describe only as rules in a table; Spec Kit has a state diagram for the connection
(`LiveConnection`), which the legacy document lacks (its flow shows only "lost → retry → connected").

## Effort

- Time or size of each format: Spec Kit documents about 1,000 lines (spec, plan, research, data model,
  contract, quickstart, 61 tasks); legacy document about 330 lines. Implementation: 6 new `lib/` files,
  9 changed `lib/` files, 7 new test files; 101 new tests (228 → 329), about 2,100 new lines of code and
  tests plus about 1,150 changed lines.
- Manual validation (T059, T074, T082): done by the owner on 2026-11-23 (web against live Binance data,
  the Linux emulator and a physical phone through F5) and reported as complete; no findings were reported.
- Implementation surprises (none predicted by either format):
  - Binance stream names: only the symbol part is lower case (`btcusdt@miniTicker`); both formats said
    "names in lower case". Fixed in the contract before the parser was implemented.
  - Under the `testWidgets` clock, awaiting a stream subscription's `cancel()` future (root zone) inside
    `LiveConnection` never completes; cancelling now closes the socket without awaiting. Found by
    bisecting four hanging tests; the rule went into `CLAUDE.md` (Async loading).
  - Widget tests need `pumpAndSettle()` after pushing a live event (the rebuild lands in the next frame).
  - Two feed rules were refined in `data-model.md`: a `LiveResumed` during a load restarts the load, and a
    failed catch-up keeps the buffered updates; `PriceFeed.setSymbols()` only remembers the set while
    paused.
  - The Android APK could not be built from this repository: `android/` had never been committed (only
    `bootstrap.sh`'s WSL copy `~/projects/fin_chart`, a stale snapshot from 2026-11-17, had it). The owner
    chose to generate it here with `flutter create`; its side effects (a sample `test/widget_test.dart`,
    an `android/**` analyzer exclude, no `INTERNET` permission for release) were handled as recorded in
    `plan.md`. Neither format had looked at the platform folders.
  - The emulator script (US5, added after implementation) first started the Windows emulator under WSL,
    which WSL's `adb` cannot reach (NAT networking, emulator on Windows' loopback): F5 fell back to the
    web server. Revised to the Linux emulator through WSLg with a `--wait` pre-launch task. The first
    design missed it because it was not checked against the goal (debugging from VS Code), only against
    "start an emulator".
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: first run (2026-11-21)
  0 CRITICAL, 2 HIGH, 4 MEDIUM, 7 LOW; second run after the fixes 2 LOW, fixed as well.
  - I1 (HIGH, design gap: no catch-up after the quiet replacement of a silent connection): the legacy
    document had the same gap (its flow caught up only after "connected again" following a loss).
    Neither format caught it; the analysis did, because it compared the state diagram with FR-009.
  - A1 (2-second chart goal not reachable with a 2000 ms push period): the legacy document also
    said "about 2 seconds"; not caught.
  - U1 (buffer during a failed load, pause during a fetch): not caught by the legacy document either.
  - I2, C1–C5, F1, A2, T1, D1, I3, U2: concern Spec Kit wording, task coverage or task citations,
    which the legacy document has no counterpart for.
  - `legacy-design.md` was revised to the same design afterwards (section "Revisions after analysis").

## Verdict

- Which document predicted the implementation better, and why: the Spec Kit documents. Every file
  they named was changed and no unnamed `lib/` file was needed; the `data-model.md` rules (merge,
  buffering, `follow`, backoff) became the test cases almost one to one, and the tasks' skeleton-first
  order kept every edit analyzable. The legacy document predicted the same components by topic but not
  the file names, the backoff sequence or the test clock approach.
- What the other format caught that this one missed: the legacy document weighed REST polling as an
  option and drew the empty-area clamping and crosshair as a flow, which the Spec Kit documents state only
  as table rules. Neither format caught the half-open connection gap (I1); `/speckit-analyze` did.
- Recommendation: keep Spec Kit as the authoritative format. For this feature the legacy document added
  little that the Spec Kit documents and the analysis did not already provide; whether to keep writing it
  stays the owner's decision (constitution "Transition Period", Sync Impact Report of v1.0.1).
