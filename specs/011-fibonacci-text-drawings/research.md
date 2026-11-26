# Research: Fibonacci Retracement and Text Notes

**Feature**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md)

The Technical Context has no open questions; the decisions below settle the design choices the spec leaves to the plan.
Everything builds on 009 (`specs/009-chart-drawings-alerts/research.md` D1–D5, D11).

## Decision 1: Two new drawing kinds; alerts restricted by type

**Decision**: `Drawing` (sealed) gets two more subclasses, `FibRetracement` and `TextNote`, next to a new sealed
intermediate `LineDrawing` that `HorizontalLine` and `TrendLine` now extend. `LineDrawing` holds the `alert` field and
`withAlert()`; `Drawing` keeps an abstract `Alert? get alert` getter (null for the two new kinds) so code that only reads
the alert (painter style, `alertDrawings` filter, existing tests) stays as it is. Code that needs a line's geometry for an
alert (`alertLevel()`, `AlertMonitor`, `AlertsScreen`, `AppState.setAlert()` / `deleteAlert()` / `updateAlert()`) takes or
checks `LineDrawing`, so its `switch` stays exhaustive with the two line kinds only.

**Rationale**: FR-008 (no alerts on the new kinds) becomes a type rule the analyzer checks, instead of extra unreachable
switch arms in the monitor and the alert list. Keeping the read-only getter on `Drawing` means no existing test changes
(they read `.alert` on values typed `Drawing`).

**Alternatives considered**:
- `alert` stays a field of every drawing and the new kinds simply never set it: every exhaustive switch over `Drawing`
  in the alert code gains two arms that can never run, and `withAlert()` on a note would be legal.
- Move `alert` off `Drawing` entirely: existing tests that read `.alert` on `Drawing` values would need casts (changed
  test lines in the assertion report for no behaviour change).

## Decision 2: Fibonacci points keep the order in which they were set

**Decision**: `FibRetracement` has `first` and `second` (`ChartPoint`), stored as set, never reordered by time
(`TrendLine` reorders `a` / `b`; this kind must not). Valid when both prices are valid and the two moments differ (as
for a trend line). The levels are derived: `levels` → `(ratio, price)` for the eleven `fibRatios` 0, 0.236, 0.382, 0.5,
0.618, 0.786, 1, 1.618, 2.618, 3.618, 4.618 with `price = second.price + ratio × (first.price − second.price)`, leaving
out levels whose price is not above zero (FR-003). Moving: `moveBy(dt, dp)` moves both points; `withEnd(0 | 1, p)`
replaces `first` / `second`.

**Rationale**: level 1 belongs to the first point set (spec Assumptions); the order is the only thing that says which
point that is. Deriving the levels keeps the stored form small and the formula in one pure, tested place.

**Alternatives considered**: store the high and the low plus a direction flag (two ways to say the same thing); store
the level prices (stale after a move).

## Decision 3: How a Fibonacci retracement is drawn and hit

**Decision**: each level is a horizontal segment from the x of the earlier moment to the x of the later one, in the
drawing colour (0, 0.5 and 1 solid, the others thinner), with a label `<ratio> (<price>)` at its left end, just above
the line, kept inside the plot area (shifted right when the left end is off screen, left when it would run under the
price axis). A thin dashed line joins the two points so the direction is visible. When selected: thicker lines and the
two handles at the points. Hit test (`hitDrawing()`, 12 px as in 009): near the first point → end 0, near the second →
end 1, near any drawn level segment or the dashed line → the whole drawing. Ratios are written by a new
`formatRatio()` (`0`, `0.236`, `1`, `4.618`).

**Rationale**: the reference app draws the levels between the two moments with ratio and price labels; handles on the
points match the trend line, so the same drag code moves ends and bodies.

**Alternatives considered**: shaded bands between levels (more paint work, not asked); labels on the price axis (eleven
axis tags would hide the grid labels).

## Decision 4: Text note geometry shared by painting and gestures

**Decision**: a note is drawn as a box (12 px text, 4 px padding, at most 180 px wide with wrapping, line breaks kept,
background of the drawing colour at low alpha with a drawing-colour border) whose left edge is at the anchor's x and
whose vertical centre is at the anchor's y, with a small dot at the anchor; a box that would run under the price axis
is shifted left to end at the plot edge (the dot stays at the anchor). The box size depends on text layout, so
`ChartFrame` receives a `noteSize` function from the painter (`CandleChartPainter.frame()`), and `ChartFrame.noteRect(note)`
is used both to paint and to hit-test: inside the box (inflated by 4 px) or within 12 px of the anchor → the note.
`ChartFrame` stays free of canvas work; without `noteSize` (tests of other drawings) a note is hit at its anchor only.

**Rationale**: 009's rule "gestures and painting use the same geometry" (`ChartFrame`) must hold for a shape whose size
comes from text layout; passing the measurement in keeps `ChartFrame` pure and testable with a fixed size function.

**Alternatives considered**: measure text inside `hitDrawing()` (pulls text layout into the pure geometry); a fixed box
size per character count (would not match the painted box for other scripts and fonts).

## Decision 5: Label layout cache for SC-002

**Decision**: the painter lays out drawing labels (Fibonacci level labels and notes) through a small cache keyed by
text, style and maximum width (bounded, cleared when full), shared by painting and `noteSize`. The 009 SC-002 paint test
gets a second case with 50 mixed drawings (Fibonacci retracements, notes and lines) against the same 2 ms limit.

**Rationale**: 50 Fibonacci retracements alone mean up to 550 labels per frame; laying each out anew on every pan frame
is the most likely way to break the 2 ms budget, while the texts rarely change.

**Alternatives considered**: no cache: rejected up front because the worst case (550 labels) is known; the paint test
is run once with the cache bypassed and once with it, and both numbers are recorded in `format-comparison.md` (T022),
so the cost of the cache's absence is documented without deciding the design on it.

## Decision 6: Placing a note goes through the chart page

**Decision**: with the text tool, a tap on the price pane calls a new `CandleChart.onPlaceNote(ChartPoint)`; the chart
page opens the note dialog and, on save, adds the `TextNote` with `AppState.addDrawing()`. The tool is put away after
save or cancel. Editing: when a note is selected, the tool row shows an edit button (`drawing-edit`) that opens the same
dialog with the current text and saves through `AppState.updateDrawing()`. The alert button (`drawing-alert`) is shown
only when a line is selected.

**Rationale**: dialogs belong to the page, like the alert sheet; `CandleChart` keeps reporting gestures only. `onPlace`
keeps its contract (a valid drawing).

**Alternatives considered**: `onPlace(TextNote(text: ''))` with the page filling in the text (an invalid drawing passed
through a callback whose contract is "placed and valid"); double tap on a note to edit (conflicts with the chart's tap
and zoom gestures; a button is discoverable).

## Decision 7: The note dialog and the length limit

**Decision**: `_NoteDialog` (a `StatefulWidget` owning its `TextEditingController`, as 008 learned for the group name
dialog) with a multi-line `TextField` (`maxLength: 100`, whose counter shows `n/100`, `minLines: 1`, `maxLines: 4`);
save is enabled only when the trimmed text is not empty; the stored text is trimmed. `TextNote.isValid` checks the same
rule: not empty after trimming, at most 100 user-perceived characters, counted with `package:characters` as the
`TextField` counts them.

**Rationale**: the counter is the spec's "shows how many characters are allowed" without a new text; counting the same
unit as the field means a text the dialog accepts is never rejected by the model (an emoji or a combined character
counts as one in both).

**Dependency (Constitution IV)**: `characters` is made a direct dependency. It is published by the Dart team, already in
`pubspec.lock` as a transitive dependency of Flutter (same version, no new code), and needed because the model is pure
and must not import Flutter to reach it; Dart's `String.length` (UTF-16 units) and `runes` count differently from the
text field, so a note accepted by the dialog could fail validation.

**Alternatives considered**: no length check in the model (a stored note could exceed the limit unnoticed); count
`runes` with a margin (two rules for one limit).

## Decision 8: Two-point placement shared by trend lines and Fibonacci

**Decision**: `_CandleChartState`'s `_trendStart` becomes `_pendingStart`, used by both two-point tools; the preview is
a `TrendLine` or a `FibRetracement` from the pending point to the pointer, depending on the tool. Changing the tool,
switching the interval or leaving the chart drops the pending point (009 behaviour). A second tap at the first point's
moment gives an invalid drawing; for the Fibonacci tool the pending point is then kept (spec edge case: the tool waits
for another point), while the trend tool keeps its 009 behaviour.

**Rationale**: one placement path for both kinds; the preview shows the eleven levels while placing.

## Decision 9: Stored form and compatibility

**Decision**: the new kinds go into the existing `drawings.<SYMBOL>` list (`"v": 1` unchanged):
`{"id":"d3","type":"fib","first":{"t":…,"p":…},"second":{"t":…,"p":…}}` (in the order set; the key names say which
point is level 1, taken from the legacy design at the owner's confirmation on 2026-11-26) and
`{"id":"d4","type":"text","at":{"t":…,"p":…},"text":"breakout"}`. Horizontal and trend lines are written exactly as
before. `SettingsStore` is unchanged (it already parses entries with `Drawing.fromJson()` and skips unreadable ones).

**Rationale**: one list keeps the drawing order that decides overlap (FR-009); the version stays 1 because no existing
entry changes and readers already skip unknown types.

**Compatibility**: a 009 / 010 build reading this data skips the new kinds; if it then saves that symbol's drawings,
they are lost. Downgrades are not supported (spec edge case).

## Decision 10: Verification

- Pure: `FibRetracement` / `TextNote` JSON round trips, invalid and unknown data, order kept, levels (rising, falling,
  flat, non-positive levels left out), moves and ends, note validity (empty, spaces, 100 / 101 characters, an emoji
  counted once); `formatRatio()`; unchanged JSON of the existing kinds.
- `ChartFrame` / `hitDrawing()`: Fibonacci ends, levels, outside the time span; note box, anchor, box shifted at the
  right edge; last drawn wins across kinds.
- `AppState`: adding, moving and editing the new kinds; `setAlert()` / `deleteAlert()` return false for them;
  `alertDrawings` never lists them.
- Widget flows (`app_flow_test.dart`): Fibonacci in three taps with a preview, cancel by tool change; note placed, empty
  text not savable, cancel, edit, delete; the alert button absent for both new kinds; drawings kept across an interval
  switch and a restart.
- SC-002: the paint test's second case (50 mixed drawings, at most 2 ms more per paint).
- By hand: quickstart (labels readable, dialog and keyboard on Android and the web).
