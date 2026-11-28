# Research: Colour and Size of Drawings

**Feature**: `013-drawing-color-size` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)

## Current painting (measured in `lib/widgets/candle_chart.dart`)

| Item | Today |
| --- | --- |
| Colour of every drawing | `CandleChartPainter.drawingColor` `0xFF42A5F5` |
| Line width (horizontal, trend) | 1.2, selected 2 |
| Fibonacci levels | major levels 1.2 (selected 2), minor levels 0.7 of that at 70 % alpha; labels 10 pt in the colour; joining line dashed, width 1, 60 % alpha |
| Text note | text 12 pt in the colour, box fill 18 % alpha, border 1 (selected 2), anchor dot radius 3 |
| Waiting alert | the whole line amber `alertColor` `0xFFFFB300` and dashed; the axis mark amber |

## D1: The style value

- **Decision**: an immutable `DrawingStyle(color, size)`: `color` is an ARGB int from `drawingColors`, `size` a step
  index 0–3 into `lineWidths` (horizontal, trend, Fibonacci) or `noteFontSizes` (text notes). Every `Drawing` has a
  `style`; `withStyle()` returns a copy with only the style changed (FR-009).
- **Rationale**: steps keep the choice small and the stored value independent of pixel tweaks; an ARGB colour (not an
  index) stays meaningful if the offered set changes. One value type for every kind keeps the controls and the storage
  uniform; only the meaning of `size` depends on the kind.
- **Alternatives considered**: free pixel values and a colour picker (spec Assumptions reject it; harder to keep
  readable); separate style classes per kind (more code, nothing gained: every kind has exactly one colour and one size).

## D2: Offered values and defaults

- **Decision**: `drawingColors` = the current drawing blue `0xFF42A5F5` first, then the eight colours of
  `IndicatorConfig.palette` (9 colours, all chosen for the dark background, none equal to it). `lineWidths` =
  1.2, 2, 3, 4; `noteFontSizes` = 10, 12, 14, 18. Defaults: blue with width step 0 (1.2) for lines and Fibonacci
  retracements, blue with text step 1 (12) for notes: exactly today's look (FR-003, SC-003).
- **Rationale**: reuses a palette already checked for the background (spec Assumptions); the first width and the
  second text size are today's values.

## D3: Painting a style

- **Decision**: one pure helper `CandleChartPainter.strokeOf(drawing, selected)` → `(color, width, dashed)`:
  the drawing's own colour always; width = the step's width, +0.8 when selected (today 1.2 → 2); `dashed` when its
  alert is waiting. Fibonacci: major levels at the width, minor at 0.7 of it and 70 % alpha, labels in the colour, the
  dashed joining line in the colour at 60 % alpha and `lineWidths[size] / 1.2` wide (1 at the default, as today;
  SC-003). Notes: `strokeOf()` gives the border width 1 (2 when selected) whatever the size step, since a note's step
  is its text size; text at `noteFontSizes[size]` in the colour, fill and dot in the colour. The axis mark of a waiting alert stays amber
  (FR-008); `alertColor` is no longer used for lines.
- **Rationale**: one place decides colour, width and dash for painting and for tests (`@visibleForTesting` not needed:
  it is a public static like `noteBoxSize`); the +0.8 keeps a selected drawing visibly thicker at every width (spec edge
  case).

## D4: Note size follows the text size

- **Decision**: `_noteLabel()` and `noteBoxSize()` take the note's font size from its style; the label cache key
  already contains the font size and the colour. `ChartFrame.noteSize` keeps receiving `noteBoxSize`, so hit tests and
  the plot-edge shift use the larger box (FR-005).
- **Rationale**: 011 already measures notes through the painter for exactly this reason; no new geometry code.

## D5: Stored data

- **Decision**: each drawing's JSON gains `"style": {"color": <ARGB int>, "size": <0–3>}`, written only when the style
  differs from its kind's default (old builds and old data keep the same bytes for unstyled drawings). Reading: a
  missing `style` → the kind's default; a colour not in `drawingColors` or a size outside 0–3 → that part takes the
  default, the drawing is kept (spec edge case). The remembered style per kind is a new `SettingsStore` key
  `drawingStyles`: `{"v": 1, "hline": {...}, "trend": {...}, "fib": {...}, "text": {...}}`; a missing or unreadable kind
  → its default.
- **Rationale**: follows the 009 / 011 JSON conventions (versioned, unreadable parts dropped, never the whole list);
  writing the default implicitly keeps SC-003 trivially true for stored data. A new key, not part of any symbol's
  setup, because the remembered style is app-wide (spec Assumptions).
- **Alternatives considered**: always writing `style` (needless change of every stored drawing on first save).

## D6: Where the remembered style is applied

- **Decision**: `AppState.addDrawing(symbol, drawing)` gives the new drawing the remembered style of its kind
  (`drawingStyleFor(kind)`); `AppState.setDrawingStyle(symbol, id, style)` restyles a drawing (position, text and alert
  unchanged) and makes the style the remembered one of its kind; both persist (`drawings.<SYMBOL>`, `drawingStyles`).
  `DrawingKind` (hline, trend, fib, text; the JSON type names) is a model enum; `Drawing.kind` gives it.
- **Rationale**: one place for both rules, testable in `test/state/` without widgets (Constitution II); the chart
  screen keeps building drawings as today.
- **Alternatives considered**: `ChartScreen` passing the style when it creates a drawing (the rule would live in a
  widget and need widget tests).

## D7: The controls

- **Decision**: a `drawing-style` icon button in the drawing tool row, shown only while a drawing is selected (next to
  `drawing-edit`, `drawing-alert`, `drawing-delete`). It opens a bottom sheet `_StyleSheet` (owned by `ChartScreen`,
  like `_NoteDialog`) with one row of colour swatches (`style-color-<i>`, the current one marked) and one row of four
  size choices (`style-size-<i>`: a line of that width, or "Aa" at that text size, the current one marked). Each tap
  applies at once through `setDrawingStyle()`; the sheet stays open until dismissed. Choosing a tool
  (`ChartScreen._toggleTool()` turning a tool on) clears the selection, so the style button and the other actions of a
  selected drawing are never shown with an active tool (spec edge case; until 013 only an interval switch cleared it). Restyling a drawing takes 3 taps:
  the button, a colour, a size (SC-001).
- **Rationale**: matches the existing selected-drawing actions; swatches and samples need no translated names; only the
  sheet title, the two row labels and the button tooltip are new texts (FR-010), plus a semantics label per swatch and
  size for accessibility.
- **Alternatives considered**: a popup menu per property (two menus, more taps); inline swatches in the tool row (not
  enough width on phones).

## D8: Wrappers and integration tests (Constitution II)

- **Decision**: no new wrapper: everything is reachable by `flutter test` (models, state, painter helper, widget flows,
  paint cost). No integration group changes.

## D9: Performance (SC-004)

- **Decision**: extend `test/widget/candle_chart_paint_test.dart` with 50 drawings in mixed colours, widths and text
  sizes; the existing bound (at most 2 ms more per paint than without drawings) applies. The label cache keys already
  include colour and font size, so mixed styles do not defeat it.

## D10: The preview uses the remembered style

- **Decision**: `CandleChart` gains `newDrawingStyle` (`DrawingStyle?`), the style the next drawing of the active tool
  will get; `ChartScreen` passes `state.drawingStyleFor(kind)` for the active tool (null without a tool). The preview of
  an unfinished trend line or Fibonacci retracement is painted with it (through `withStyle()`), so it looks like the
  drawing that `addDrawing()` will store. The drawing reported by `onPlace` may carry it too; `addDrawing()` still
  applies the remembered style (D6), so the stored result does not depend on the widget.
- **Rationale**: found by the legacy design (format-comparison.md): without it a trend line is previewed blue and
  thin and placed red and thick.
- **Alternatives considered**: `CandleChart` reading `AppState` (the widget would learn about settings); leaving the
  preview in the default style (visible mismatch).

## D11: The axis price label of a horizontal line

- **Decision**: the price box of a horizontal line on the price axis is filled with the line's own colour (today
  `_colorOf()`, so amber while waiting); its text is black or white, whichever contrasts more with the fill
  (`CandleChartPainter.labelTextOn(Color)`, pure: black when the fill's relative luminance is above 0.5). For the default
  blue this stays white (today's look, SC-003). The amber alert mark next to it is unchanged (FR-008).
- **Rationale**: found by the legacy design: once `_colorOf()` goes away the box colour was undefined, and white text
  on the white or yellow swatch is unreadable.
- **Alternatives considered**: always the default blue box (the label no longer tells which line it belongs to);
  always white text (unreadable on white and yellow).
