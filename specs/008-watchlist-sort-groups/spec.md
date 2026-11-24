# Feature Specification: Watchlist Change Percentage, Sorting and Groups

**Feature Branch**: `008-watchlist-sort-groups`

**Created**: 2026-11-24

**Status**: Draft

**Input**: User description: "008" — roadmap item 2 (renumbered after 007), proposed in the 007 handoff note:
"Watchlist sorting, groups, change percentage."

## Clarifications

### Session 2026-11-24

- Q: Over which period is the change measured? → A: since the start of the current day in UTC (the open of the
  current daily candle), not a rolling 24 hours.
- Q: Is sorting a lasting mode or a one-time action? → A: a lasting mode: the list keeps itself sorted as prices and
  changes move, and switching back to "manual" restores the owner's own order, which sorting never overwrites.
- Q: Are groups separate lists or sections of one list? → A: separate lists that the owner switches between, one
  visible at a time; a symbol may be in several lists.
- Q (design confirmation): what happens when fetching the day open fails? → A: retry up to 3 times; only when all
  retries fail does the change show "—". During the retries the last shown values stay.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See how much each market moved (Priority: P1)

The owner opens the watchlist to check their markets. Next to each symbol's price they see how much the price has
changed in percent since the start of the current day in UTC (against the open of today's daily candle, the same
reference as the last candle of the 1d chart), shown in a rising color with a plus sign when up, a falling color with a
minus sign when down, and a neutral color when unchanged. The percentage updates live together with the price.

**Why this priority**: today the watchlist shows only the last price, so the owner has to open every chart to see
which markets are moving. The change percentage is what a watchlist is mostly read for, and sorting by change (US2)
depends on it.

**Independent Test**: open the watchlist with symbols that rose, fell and did not move: each row shows the change
with the right sign and color; a live price update changes the percentage without a reload.

**Acceptance Scenarios**:

1. **Given** BTCUSDT opened today (UTC) at 50 000 and now trades at 51 172.50 (+2.345 %), **When** the watchlist shows
   it, **Then** the row shows `+2.35%` in the rising color next to the price.
2. **Given** ETHUSDT down 1.2 %, **When** the watchlist shows it, **Then** the row shows `-1.20%` in the falling color.
3. **Given** a symbol whose price equals the reference price, **When** the watchlist shows it, **Then** the row shows
   `0.00%` in the neutral color.
4. **Given** the watchlist is open and live, **When** a new price arrives for a symbol, **Then** its percentage is
   recomputed and shown within the same update as the price.
5. **Given** the change is not known yet (loading, or the data source has none for that symbol), **When** the
   watchlist shows the row, **Then** it shows "—" for the change, as it already does for a missing price.
6. **Given** the watchlist is open across 00:00 UTC, **When** the new day starts, **Then** the change of every symbol
   is measured against the new day's open from then on (shortly after midnight it is close to `0.00%`), without
   reopening the watchlist.

---

### User Story 2 - Put the watchlist in the order I want (Priority: P2)

The owner wants the markets they care about most at the top. They can move symbols up and down by hand, and they can
also sort the list by symbol name, by price or by change percentage, ascending or descending. A sort is a lasting mode: while it is
chosen, the list keeps itself sorted as prices and changes move. Switching back to "manual" shows the owner's own
order again, which a sort never overwrites. Moving a symbol by hand is only possible in the manual order. The
chosen sort and the manual order are kept after a restart.

**Why this priority**: with more than a handful of symbols the insertion order stops being useful; ordering is the
next most frequent need after seeing the change, and it works without groups.

**Independent Test**: move a symbol to the top by hand, restart: it is still at the top. Sort by change descending:
the largest gainer is first. Both are testable with the default two symbols plus a few added ones.

**Acceptance Scenarios**:

1. **Given** the watchlist BTCUSDT, ETHUSDT, SOLUSDT, **When** the owner moves SOLUSDT to the top by hand, **Then**
   the list shows SOLUSDT, BTCUSDT, ETHUSDT, and the same order after a restart.
2. **Given** three symbols with changes +3 %, −1 % and +1 %, **When** the owner sorts by change descending, **Then**
   the list shows them in the order +3 %, +1 %, −1 %.
3. **Given** a sort by name ascending, **When** the owner adds a new symbol, **Then** it appears at its place in the
   sorted order.
4. **Given** a manual order, **When** the owner adds a new symbol, **Then** it appears at the end of the list (as
   today).
5. **Given** a sort by price or change and a symbol without a known price or change, **When** the list is sorted,
   **Then** that symbol is placed after all symbols with a value, in either direction.
6. **Given** a sort by change descending, **When** a live update makes ETHUSDT's change larger than BTCUSDT's, **Then**
   ETHUSDT moves above BTCUSDT without any action by the owner (FR-008 still applies).
7. **Given** the manual order BTCUSDT, ETHUSDT, SOLUSDT and a sort by change, **When** the owner switches back to
   manual, **Then** the list shows BTCUSDT, ETHUSDT, SOLUSDT again.

---

### User Story 3 - Keep markets in groups (Priority: P3)

The owner follows different kinds of markets (for example majors, altcoins, stablecoin pairs) and wants to see them
apart. Besides the full watchlist ("All", which always exists and holds every followed symbol), they can create
named groups, rename and delete them. The watchlist page shows one list at a time, and the owner switches between
"All" and the groups at the top of the page. A symbol may be in several groups. Each list has its own manual order
and its own sort (US2). The groups, their contents and the list last shown are kept after a restart.

**Why this priority**: groups matter once the watchlist is long; ordering (US2) already helps with a medium-sized
list, so groups come last.

**Independent Test**: create a group "Majors", put BTCUSDT and ETHUSDT in it, switch between "All" and "Majors",
restart: the group, its symbols and the list shown are still there; deleting the group never removes a symbol from
"All".

**Acceptance Scenarios**:

1. **Given** no groups, **When** the owner creates a group "Majors" and adds BTCUSDT to it, **Then** "Majors" shows
   only BTCUSDT, "All" still shows every symbol, and both are the same after a restart.
2. **Given** groups "Majors" and "Watching", **When** the owner adds BTCUSDT to both, **Then** BTCUSDT appears in both
   groups and once in "All".
3. **Given** the group "Majors" is shown, **When** the owner adds a new symbol with the add button, **Then** the
   symbol is added to the watchlist ("All") and to "Majors".
4. **Given** the group "Majors" is shown, **When** the owner removes BTCUSDT from it, **Then** BTCUSDT leaves "Majors"
   only and stays in "All" and in other groups. **Given** "All" is shown, **When** the owner removes BTCUSDT,
   **Then** it leaves the watchlist and every group.
5. **Given** a group "Majors", **When** the owner renames it to "Large caps", **Then** the new name is shown and its
   symbols are unchanged.
6. **Given** a group with symbols, **When** the owner deletes it and confirms, **Then** the group is gone, "All" is
   shown, and every symbol is still in "All"; cancelling changes nothing.
7. **Given** a group name that is empty or already used by another group (or equal to the name of "All" in either
   language), **When** the owner tries to save it, **Then** it is refused with a message and nothing changes.
8. **Given** "Majors" sorted by change and "All" in manual order, **When** the owner switches between them, **Then**
   each list keeps its own sort and order.
9. **Given** groups, **When** the owner opens a symbol's chart from any list, **Then** the chart opens as today (its
   own indicators and remembered view, 007), and going back shows the same list.

---

### Edge Cases

- An empty watchlist or an empty group shows a hint instead of an empty list, as the watchlist does today.
- Prices load but the change does not (or the other way round): each column shows what it has, the other "—". The
  change is given up only after 3 failed retries (FR-003).
- A live update reorders a list sorted by price or change: the row the owner is about to tap must not jump away
  under their finger. While a touch or scroll is in progress the rows keep their positions (values still update in
  place); the list re-sorts as soon as the touch or scroll ends (FR-008).
- Two symbols with the same sort value keep their manual order relative to each other (stable sort).
- A very large change (for example +1250 %) or a price of 0 as reference: the percentage is shown with the same
  format; a reference price of 0 gives "—", never a division error.
- Stored order or groups that are unreadable after an update: the app falls back to today's behavior (the watchlist
  in its stored order, no groups) instead of failing; the watchlist itself is never lost.
- A symbol removed from the watchlist disappears from every group.
- The list last shown was a group that no longer exists (deleted, or unreadable after an update): "All" is shown.
- Adding a symbol that is already in the watchlist while a group is shown: it is added to that group (if not already
  there) instead of being refused; it is refused only when it is already in the shown list.
- The language is switched: group names stay as the owner typed them; the name of "All" and all built-in texts
  (sort names, dialogs, messages) change language.
- Midnight UTC while the app is hidden: when the watchlist is shown again, the change is measured against the new
  day's open.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The watchlist MUST show for each symbol its change in percent since the start of the current UTC day
  (against the open of the current daily candle), with two decimals, a plus sign for positive and a minus sign for
  negative values; a new UTC day starts a new reference.
- **FR-002**: Positive, negative and zero changes MUST be distinguishable by color as well as by sign, using the
  rising and falling colors of the chart's candles and a neutral color for zero.
- **FR-003**: The change MUST update live whenever the price of that symbol updates, and show "—" while it is not
  known. A failed fetch of the day opens MUST be retried up to 3 times before the change is given up as unknown;
  during the retries the last shown values stay.
- **FR-004**: Users MUST be able to move a symbol up and down in the manual order of the shown list; moving is not
  offered while a sort is chosen.
- **FR-005**: Users MUST be able to sort the shown list by symbol name, price or change percentage, each ascending or
  descending, and return to the manual order. A sort is a lasting mode: the list stays sorted as values change, and
  it never changes the manual order.
- **FR-006**: The manual order and the chosen sort of every list MUST be kept across restarts and web reloads.
- **FR-007**: Sorting MUST be stable, and symbols without a value for the sort key MUST come last in either direction.
- **FR-008**: A live update MUST NOT move rows while the owner is touching or scrolling the list; values update in
  place, and the list re-sorts once the touch or scroll ends.
- **FR-009**: Users MUST be able to create, rename and delete named groups; names are trimmed, MUST NOT be empty and
  MUST be unique (ignoring letter case), and MUST NOT equal the name of "All" in either language.
- **FR-010**: Users MUST be able to put a symbol into one or more groups and take it out of a group again; "All"
  always holds every symbol of the watchlist and cannot be renamed or deleted.
- **FR-011**: The watchlist page MUST show one list at a time and let the owner switch between "All" and every group;
  groups, their names, their symbols and the list last shown MUST be kept across restarts and web reloads.
- **FR-012**: Deleting a group MUST ask for confirmation and MUST NOT remove its symbols from the watchlist.
- **FR-013**: Removing a symbol while "All" is shown MUST remove it from the watchlist and every group; removing it
  while a group is shown MUST remove it from that group only.
- **FR-014**: All new texts MUST be available in Traditional Chinese and English; group names are shown as typed.
- **FR-015**: Unreadable stored order, sort or groups MUST fall back to the manual order and no groups without losing
  the watchlist.
- **FR-016**: Opening a chart, its indicators and its remembered view MUST behave as before (007), whatever the
  order or group.
- **FR-017**: Adding a symbol while a group is shown MUST add it to the watchlist (if new) and to that group; it is
  refused only when it is already in the shown list.

### Key Entities

- **Watchlist ("All")**: every symbol the owner follows, in its own manual order; always exists.
- **Change**: the price change of a symbol in percent against the open of the current UTC day; unknown until data
  for it arrives.
- **Sort choice**: manual, or a key (name, price, change) with a direction (ascending, descending); one per list.
- **Group**: a name chosen by the owner and some symbols of the watchlist, in the group's own manual order, with its
  own sort choice. A symbol may be in several groups.
- **Shown list**: "All" or one group; the list the watchlist page shows and opens with.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With the watchlist open, the owner can tell for every symbol whether it rose or fell and by how much
  without opening any chart (0 extra taps).
- **SC-002**: A live price change is reflected in the symbol's percentage in the same update as the price, never
  later.
- **SC-003**: The owner can put any symbol at the top of the list with one drag (or with 2 taps per position using
  the row buttons), and the order survives 100 % of restarts and web reloads.
- **SC-004**: Sorting 50 symbols by change takes no perceivable time (the sorted list is shown in the next frame).
- **SC-005**: Creating a group and putting two symbols into it takes at most 8 taps (typing not counted: create and
  save, then add each symbol from the shown group with the add button and a pick); switching between two lists
  takes 1 tap.
- **SC-006**: No existing watchlist is lost or reordered by updating to this version; the first start shows the
  same symbols in the same order as before.

## Assumptions

- The data source provides, without an account, the open of the current UTC day for every symbol (Binance public
  market data has daily candles that start at 00:00 UTC).
- The rising and falling colors are the same as for the chart's candles; no setting for them is added.
- Price alerts, notes per symbol and syncing groups between devices are out of scope.
- Moving symbols between positions by drag (long press) is the expected gesture on Android and Web; buttons for up
  and down remain available where drag is impractical (for example in tests and with a mouse).
- The watchlist stays the single source of which symbols the app follows; groups only arrange symbols of the
  watchlist.
- The language follows only the in-app language setting, as today (003).
