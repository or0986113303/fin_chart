# Format Comparison: Watchlist Change Percentage, Sorting and Groups

- Feature: `specs/008-watchlist-sort-groups/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/watchlist.md`, `quickstart.md`,
  `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats were complete and before `/speckit-implement`. The "Actually changed" column of
> "Implementation Scope" and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Change since 00:00 UTC, format, colour, "—" (FR-001–FR-003) | found (D1, D4; `formatPercent` / `percentSign`) | found (flow, test plan) | Spec Kit states that the colour follows the rounded value, so `-0.004` is `0.00%` in the neutral colour; legacy lists the rounding test only |
| New reference after midnight, also when hidden (US1 scenario 6, edge case) | found (D3: timer, resume, stale opens give "—") | found (timer, resume) | only Spec Kit says what is shown when the midnight fetch fails |
| Manual order, lasting sort, stable, missing last (FR-004–FR-007) | found (D6, D8) | found (flow) | same rules |
| Rows held during a touch or scroll (FR-008) | found (D7: pointer and scroll notifications, added symbols meanwhile) | found (flow) | Spec Kit names the mechanism and the added-symbol case |
| Group rules, "All" reserved in both languages (FR-009) | found (D10) | open item | legacy leaves the reserved name open |
| Removal in All vs in a group, add in a group (FR-013, FR-017) | found (D12) | found (second flow diagram) | same; legacy shows it as one picture |
| A delisted symbol in the batch request | found (D2: per-symbol retry, verified behaviour of the endpoint) | open item | |
| Persistence and independent fallback (FR-006, FR-011, FR-015, SC-006) | found (D11) | found (data table) | same; key names differ |
| Texts in both languages (FR-014) | found (members listed; `symbolAlreadyInWatchlist` kept) | found (one line) | |
| Existing tests keep their meaning (Constitution III) | found (remove key and string kept) | missing | legacy moves `addSymbol` / `removeSymbol` tests to a new class, which the assertion report would list as changed |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Where the watchlist state lives | `AppState` (extended) | new `WatchlistState` | yes | legacy keeps `AppState` smaller but touches `main.dart` / `app.dart` and moves existing tests; Spec Kit keeps one state object and the existing API |
| Source of the day open | `fetchDayOpens()` with `ticker/tradingDay`, chunks of 100, per-symbol retry | `fetchDayOpens()` with `ticker/tradingDay` | no | Spec Kit verified the endpoint and the batch failure mode |
| Live stream | miniTicker unchanged | miniTicker unchanged | no | both rejected `kline_1d` |
| Midnight and failures | timer + resume; a failed fetch retried 3 times (2 / 4 / 8 s), then stale opens hidden | timer + resume; failures not covered | partly | the retries were added by the owner at design confirmation (2026-11-24); neither format had proposed them |
| Group identity | generated `g<n>` | generated `g<n>` | no | |
| Storage keys | `groups`, `listSorts`, `shownList`; `"v": 1` | `watchGroups`, `watchSorts`, `watchShown`; `"version": 1` | naming only | Spec Kit follows the `"v"` field used by 007 |
| Sort representation | `ListSort` (`SortKey?` + `descending`) | `SortMode` (`SortColumn` incl. `none`) | naming only | |
| Reordering UI | `ReorderableListView` + row menu (move up / down, groups) | `ReorderableListView` (buttons not detailed) | partly | |

Alternatives considered: Spec Kit has 12 decisions in research.md, most with alternatives; the legacy document has 5
options in two tables (A/B for the state, C/D/E for the day open).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/day_open.dart` (new) | yes | yes | yes |
| `lib/models/list_sort.dart` / `sort_mode.dart` (new) | yes | yes | yes (`list_sort.dart`) |
| `lib/models/watch_group.dart` (new) | yes | yes | yes (also `isGroupId()`, used by the store) |
| `lib/state/watchlist_state.dart` (new) | no | yes | no |
| `lib/state/app_state.dart` | yes (extended) | yes (watchlist moved out) | yes, extended; now imports `l10n/app_strings.dart` for the reserved names |
| `lib/state/price_feed.dart` | yes | yes | yes |
| `lib/data/market_repository.dart`, `binance_repository.dart` | yes | yes | yes |
| `lib/data/settings_store.dart` | yes | yes | yes |
| `lib/screens/watchlist_screen.dart` | yes | yes | yes, rewritten (chips, dialogs, `_GroupNameDialog`, hold, `Wrap` subtitle) |
| `lib/util/format.dart` | yes | yes | yes |
| `lib/l10n/app_strings*.dart` | yes | yes | yes (23 members) |
| `lib/main.dart`, `lib/app.dart` | no | yes | no |
| `test/support/fake_repository.dart` | yes | yes | yes (also `setChanges()`) |
| `specs/architecture.md`, `CLAUDE.md` | yes | no | yes |
| `test/widget/app_flow_test.dart` (existing "pull to refresh" test) | no | no | yes: only the fling target, `ListView` → `RefreshIndicator` (the manual order is a `ReorderableListView`); no expectation changed |
| `contracts/watchlist.md` | — | — | yes: `Key('groups-done')` added |

Diagrams:
- The legacy flow diagrams show the row-order decision (manual / sorted / held) and the two removal paths in one
  picture each; the Spec Kit documents state them as rules in research.md and the contract.
- The Spec Kit data-model state diagram covers the life of a group (shown, hidden, deleted, unreadable at load); the
  legacy document has no equivalent.

## Effort

- Spec Kit documents (plan, research, data model, contract, quickstart): about four times the text of the legacy
  document.
- Issues found by `/speckit-analyze` (round 1, 2026-11-24): 10 findings, 0 CRITICAL, 1 HIGH, 4 MEDIUM, 5 LOW, all
  fixed before implementation.
  - HIGH: SC-004 (sorting speed) had no task. Fixed: a 200-symbol timing test in T019.
  - MEDIUM:
    - the midnight timer was armed only after a success, so a failure at midnight was never retried at the next
      midnight. Fixed: also armed after the retries gave up.
    - the 40-character name limit was only in the text field. Fixed: `GroupNameError.tooLong` in
      `validateGroupName()`.
    - whether day opens are fetched when the price fetch fails was open. Fixed: always fetched.
    - FR-008 tests covered a held pointer only. Fixed: scroll and "added while held" cases in T022.
  - LOW: SC-005 tap count (path stated), "All" menu items absent (test added), SC-003 wording, the price `Text` kept
    separate for existing assertions, the `ListId` citation form.
  - Round 2: 1 LOW (stored groups with an invalid or duplicate name on load), fixed in data-model "Loading" and T031.
  - Round 3: while checking the L1 fix, one LOW drift: whether the store or `AppState` skips invalid stored groups
    (T030 vs data-model "Loading"). Fixed: the store checks id and name, `AppState` checks symbols against the
    watchlist; research D11, T030 and T031 aligned.
  - Legacy document: it shares none of the HIGH / MEDIUM findings explicitly; its flow diagram has the same midnight
    gap (no failure path at all), and it has no test plan for performance either.
- Before analysis, the legacy document already shows two gaps that the Spec Kit documents had resolved: the batch
  failure with a delisted symbol and the reserved "All" name (both left as open items).

- Implementation (2026-11-24, three phases, each ending with a passing `scripts/check.sh`): tests 464 → 498 (US1) →
  529 (US2) → 569 (US3); zero analyzer issues; the assertion report listed nothing after each phase.
  - Problems found by existing tests: the 360 px layout test caught the row subtitle overflowing once the row menu and
    drag handle were added (fixed with `Wrap`); the pull-to-refresh test looked for a `ListView`, which the manual order
    no longer is (fling target changed, expectations unchanged).
  - Problems found by the new tests: the name dialog disposed its text controller while the dialog was still closing;
    two of the new tests were wrong themselves (a record compared lists by identity; a scroll test found the new chip
    row first) and were corrected.
  - Process slips: several edits used a type or import before adding it (or added it before its first use), each fixed
    by the next edit; the analyzer hook caught every one.

## Manual Validation (T039)

- The owner validated each story on the web after its phase (2026-11-24): US1 (change column, colours, live update),
  US2 (manual order by drag and row menu, lasting sort, hold under a finger, back to manual) and US3 (groups, switching,
  add / remove semantics, rename and delete, restart).
- "Update from an earlier version" (quickstart): covered by the automated tests (`watchlist` keeps its format; the new
  keys are absent, giving no groups, manual order and "All"); not reported separately by the owner.

## Verdict

- **Spec Kit predicted the actual changes better.** Every file it listed was changed and nothing it left out was needed
  except test and contract details. The legacy document predicted a `WatchlistState` and changes to `main.dart` /
  `app.dart` that were not made, and left the two questions open (delisted symbol, reserved "All") that the Spec Kit
  research had already settled with a verified endpoint behaviour.
- The legacy flow diagrams were the quicker read for the row-order decision and the two removal paths; the Spec Kit
  rules were what the tests were written from.
- Neither format foresaw the layout and widget-type consequences of adding row controls (narrow-screen overflow, the
  list no longer being a `ListView`); both were caught by existing tests, not by either design.
