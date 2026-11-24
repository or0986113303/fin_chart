# Quickstart: Watchlist Change Percentage, Sorting and Groups

Feature: [spec.md](spec.md) · Contract: [contracts/watchlist.md](contracts/watchlist.md)

## Prerequisites

- Branch `008-watchlist-sort-groups`, `scripts/check.sh` passing.
- Web: `flutter run -d web-server --web-port 8080` (VS Code: "Web (no debugging, reload-safe)"), open
  http://localhost:8080 in a Windows browser. Live Binance data, so prices and changes move.

## Automated checks

`scripts/check.sh` runs all of them. Where each rule is tested:

| Rule | Test file |
| --- | --- |
| `dayChangePercent`, `DayOpen.isFor` | `test/models/day_open_test.dart` |
| `formatPercent`, `percentSign` (incl. `-0.004` → `0.00%`) | `test/util/format_test.dart` |
| `sortSymbols` (stable, missing values last, case-insensitive names; 200 symbols under 100 ms, SC-004) | `test/models/list_sort_test.dart` |
| `validateGroupName`, `nextGroupId`, `ListSort` / `ListId` parsing | `test/models/watch_group_test.dart`, `test/models/list_sort_test.dart` |
| `parseDayOpens`, chunks of 100, per-symbol retry | `test/data/binance_repository_test.dart` |
| `PriceFeed` day opens, changes, midnight timer, 3 retries (2 / 4 / 8 s) then "—", pause | `test/state/price_feed_test.dart` (injected `now`, `testWidgets` fake clock as in the `LiveConnection` tests) |
| `AppState` groups, sorts, shown list, persistence, fallback | `test/state/app_state_test.dart`, `test/data/settings_store_test.dart` |
| Flows: change shown and live, sort and manual order, FR-008 hold, groups, both languages | `test/widget/app_flow_test.dart` |

## Manual validation (web)

1. **Change** (US1): the watchlist shows a percentage next to each price; green with `+` when up, red with `-` when
   down. Open BTCUSDT 1d: the last candle's open and close give the same percentage (within rounding).
2. **Live** (US1): watch a row for 10 s: the percentage changes together with the price.
3. **Manual order** (US2): add SOLUSDT; move it to the top by drag (or row menu "Move up" twice). Reload the page: the
   order is kept.
4. **Sort** (US2): sort by change descending: the largest gainer is first; wait for live updates: rows reorder by
   themselves. Hold the mouse button down on a row for a few seconds: rows do not move; release: they re-sort.
5. **Back to manual** (US2): choose "Manual": the order of step 3 is back. Reload: the chosen sort is kept.
6. **Groups** (US3): create "Majors" (the new chip is selected); with "Majors" shown, add BTCUSDT and ETHUSDT with
   the add button (count the taps: at most 8 including create and save, SC-005); then add SOLUSDT to it with the row
   menu "Groups…" from "All". Switch between "All" and "Majors" with one tap each. Create "Watching" and add BTCUSDT to it
   too: it is in both groups.
7. **Add and remove in a group** (US3): with "Majors" shown, add XRPUSDT: it appears in "Majors" and in "All". Remove
   ETHUSDT in "Majors": it stays in "All".
8. **Rename, invalid names, delete** (US3): rename "Majors" to "Large caps"; try an empty name, "watching" and "All":
   each is refused with a message. With "All" shown, the app bar menu has no rename or delete item. Delete "Large caps" and confirm: "All" is shown with every symbol.
9. **Per-list sort and restore** (US3): sort "Watching" by name, keep "All" manual; switch back and forth; reload with
   "Watching" shown: it opens on "Watching", sorted by name. Open a chart from it and go back: "Watching" is still shown.
10. **Language**: switch to English and back: built-in texts change, group names stay as typed.

## Update from an earlier version

1. On `develop` (before this feature), run the app and set a watchlist of four symbols in a known order.
2. Switch to this branch and run again: the same four symbols in the same order, "All" shown, no groups, manual
   order (SC-006).
