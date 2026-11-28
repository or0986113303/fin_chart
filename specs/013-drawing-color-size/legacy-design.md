# Colour and Size of Drawings (legacy design format)

- Date: 2026-11-28
- Branch: `013-drawing-color-size`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

Drawings (009 lines, 011 Fibonacci retracements and text notes) are all painted in one blue (`0xFF42A5F5`) with a
1.2 px stroke (2 px when selected), notes at 12 px text. With several drawings on one chart the owner cannot tell them
apart, and a note cannot be given weight. A waiting alert also recolours its line amber, which would hide any colour
the owner picks.

The owner will see one more action in the chart's tool row while a drawing is selected: a style button that opens a
small sheet with colour swatches and four size steps. A tap on a swatch or a size restyles the drawing at once. The
style is stored with the drawing, and each kind (horizontal line, trend line, Fibonacci, note) remembers the last style
chosen for it, so the next drawing of that kind starts with it. A line with a waiting alert keeps its colour and is
drawn dashed.

Reference: the TradingView mobile app's drawing toolbar (colour and thickness of the selected drawing); only the
interaction is followed, not its look.

## Requirements and Constraints

- Functional:
  - Every drawing has a style: a colour from a fixed set of at least eight colours readable on the dark background, and
    a size step (four line widths for lines and Fibonacci; four text sizes for notes).
  - Default style = today's look: blue `0xFF42A5F5`, the first width (1.2 px), the second text size (12 px).
  - Style controls only while a drawing is selected; at most three taps after selecting (open, colour, size).
  - Fibonacci: one colour and width for all levels, labels and the joining line; major / minor distinction stays.
  - Note: box, hit area and plot-edge shift follow the text size.
  - Stored with the drawing; old drawings load with the default style; unreadable parts take the default.
  - Remembered style per kind, app-wide, across restarts; new drawings of the kind start with it (the preview too).
  - Waiting alert → dashed in its own colour; the amber alert mark on the axis stays.
  - Restyling never changes position, text or alert.
  - New texts in Traditional Chinese and English; colours shown as swatches only.
- Non-functional: 50 drawings in mixed styles add at most 2 ms per paint (SC-004, as in 009 / 011); every scenario
  covered by automated tests (Constitution II).
- Constraints: models stay pure (no Flutter `Color` in `lib/models/`, ARGB `int` as in `IndicatorConfig`); gestures and
  painting share `ChartFrame`; drawings never change the price range; only `AlertMonitor` evaluates alerts; new
  settings follow the `AppState` mutator pattern (validate → unchanged returns `true` silently → notify → write).

## Options

### Where the style lives

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | A `DrawingStyle` value (colour + size step) as a field of the sealed `Drawing`, carried by every `copyWith` | one place; `withStyle()` on every kind; the painter reads it directly; JSON in the drawing | every subclass constructor, `==`, `hashCode`, `toJson` changes |
| B | A separate map `drawingId → style` per symbol beside the drawings (own key) | drawings untouched | two stores to keep in step (delete, id reuse, import); painter needs a lookup; easy to lose on a move |

**Choice**: Option A. The style belongs to the drawing like its points, and the sealed class makes the analyzer show
every place that must carry it.

### How the size is stored

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | A step index 0–3; the kind maps it to pixels (width table for lines / Fibonacci, text-size table for notes) | one field for both kinds; values can be retuned without migrating stored data; validation is a range check | the stored number means different things per kind |
| B | The pixel value itself (`1.2`, `18`) | self-describing | free values must be validated against two tables; retuning sizes breaks old data |

**Choice**: Option A.

### How the colour is stored

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | ARGB `int`, accepted only when it is in the drawing palette, otherwise the default colour | readable JSON; palette order can change; same form as moving averages | a palette entry removed later turns drawings blue |
| B | Palette index | compact | reordering the palette recolours stored drawings |

**Choice**: Option A.

### Palette

The drawing palette is the drawing blue `0xFF42A5F5` first, then `IndicatorConfig.palette` (orange, blue, pink, green,
yellow, purple, cyan, white): nine colours, none equal to the dark background. Kept as its own constant
(`drawingPalette` in `lib/models/drawing_style.dart`) built from `IndicatorConfig.palette`, so a later change to the
moving-average palette is a visible decision for drawings too.

### Where a new drawing gets the remembered style

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | `AppState.addDrawing()` replaces the style with the remembered style of the drawing's kind | one place for every path (tool tap, note dialog); unit-testable without widgets | the drawing passed in carries a style that is ignored |
| B | `ChartScreen` applies it in `_place()` / `_placeNote()` before `addDrawing()` | `AppState.addDrawing()` stays literal | two call sites; easy to miss in a new tool |
| C | `CandleChart` creates drawings with a style passed in by the page | the preview and the placed drawing agree by construction | the widget learns about settings |

**Choice**: Option A for storing, plus a `newDrawingStyle` parameter on `CandleChart` (from
`AppState.drawingStyleFor(kind)`, given by `ChartScreen` for the active tool) used only to paint the preview, so the
preview already looks like the drawing that will be placed.

### Style controls

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Style button in the tool row (selected drawing) → bottom sheet: a row of swatches and a row of four size buttons; each tap applies at once, the sheet stays open | three taps (SC-001); same pattern as the alert sheet; works on narrow phones | the sheet covers the lower chart while open |
| B | Swatches and sizes inline in the tool row | no sheet | the row already holds four tools and up to three actions; no room on a phone |
| C | Long press on a drawing opens a menu | quick | long press is the crosshair gesture |

**Choice**: Option A.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screens
    CS["ChartScreen<br/>drawing-style button (selected drawing),<br/>_StyleSheet: swatches + size steps,<br/>newDrawingStyle for the active tool"]:::changed
  end
  subgraph widgets
    CC["CandleChart<br/>newDrawingStyle → preview"]:::changed
    P["CandleChartPainter<br/>colour / width / text size from the style,<br/>dashed = waiting alert, axis label text contrast"]:::changed
    F["ChartFrame<br/>noteSize per note (text size)"]
  end
  subgraph state
    AS["AppState<br/>drawingStyleFor(kind), restyleDrawing(),<br/>addDrawing applies the remembered style"]:::changed
    AM["AlertMonitor (withAlert keeps the style)"]
  end
  subgraph models
    DS["DrawingStyle, DrawingKind,<br/>drawingPalette, lineWidths, noteTextSizes"]:::new
    D["Drawing (style field, kind, withStyle)"]:::changed
  end
  subgraph data
    SS["SettingsStore<br/>drawings.SYMBOL (style inside),<br/>drawingStyles (new key)"]:::changed
  end
  subgraph l10n
    L["AppStrings: drawingStyle, styleColour,<br/>lineWidth, textSize, size step names"]:::changed
  end
  CS --> CC
  CS --> AS
  CS --> L
  CC --> P
  CC --> F
  P --> D
  P --> DS
  F --> D
  AS --> D
  AS --> SS
  AM --> AS
  D --> DS
  SS --> D
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

Restyling a selected drawing and placing the next one:

```mermaid
flowchart TD
  SEL["Owner selects a drawing (no tool)"] --> BTN["Tool row shows drawing-style"]
  BTN --> OPEN["Tap: _StyleSheet opens with the drawing's style marked"]
  OPEN --> PICK{"Tap a swatch or a size?"}
  PICK -- swatch --> RC["style.copyWith(colour)"]
  PICK -- size --> RS["style.copyWith(step)"]
  RC --> R["AppState.restyleDrawing(symbol, id, style)"]
  RS --> R
  R --> V{"Drawing exists and style valid?"}
  V -- no --> F["return false, nothing changes"]
  V -- yes --> SAME{"Same as now?"}
  SAME -- yes --> T["return true, no notify / write"]
  SAME -- no --> U["replace drawing.withStyle(style);<br/>remembered[kind] = style; notify"]
  U --> W["write drawings.SYMBOL and drawingStyles"]
  W --> PAINT["Chart repaints; sheet stays open"]
  PAINT --> NEXT["Later: tool tap places a drawing of that kind"]
  NEXT --> ADD["addDrawing: withStyle(drawingStyleFor(kind)), next id"]
```

Painting one drawing:

```mermaid
flowchart TD
  D["drawing, selected?"] --> C["colour = Color(style.colorValue)"]
  C --> K{"kind"}
  K -- "line / fib" --> W["width = lineWidths[step] (+0.8 when selected)"]
  K -- note --> TS["text size = noteTextSizes[step];<br/>box from noteBoxSize(note)"]
  W --> A{"LineDrawing with waiting alert?"}
  A -- yes --> DASH["dashed, own colour"]
  A -- no --> SOLID["solid, own colour"]
  DASH --> AX["hline: axis price label in its colour,<br/>label text black or white by luminance,<br/>amber alert mark"]
  SOLID --> AX
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class DrawingKind {
    <<enumeration>>
    hline
    trend
    fib
    text
    +String tag
  }
  class DrawingStyle {
    +int colorValue
    +int sizeStep
    +DrawingStyle defaultFor(DrawingKind kind)$
    +copyWith(colorValue, sizeStep) DrawingStyle
    +toJson() Map
    +fromJson(Object? json, DrawingKind kind)$ DrawingStyle
  }
  class Drawing {
    <<sealed>>
    +String id
    +DrawingStyle style
    +DrawingKind kind
    +withStyle(DrawingStyle style) Drawing
  }
  class LineDrawing {
    <<sealed>>
    +Alert? alert
  }
  Drawing <|-- LineDrawing
  LineDrawing <|-- HorizontalLine
  LineDrawing <|-- TrendLine
  Drawing <|-- FibRetracement
  Drawing <|-- TextNote
  Drawing *-- DrawingStyle
  Drawing ..> DrawingKind
  class AppState {
    +drawingStyleFor(DrawingKind kind) DrawingStyle
    +restyleDrawing(String symbol, String id, DrawingStyle style) Future~bool~
    +addDrawing(String symbol, Drawing drawing) Future~Drawing?~
  }
  class SettingsStore {
    +loadDrawingStyles() Future~Map~
    +saveDrawingStyles(Map styles) Future~void~
  }
  AppState ..> SettingsStore : writes
  AppState --> Drawing : per symbol
  AppState --> DrawingStyle : remembered per kind
  class CandleChartPainter {
    +strokeOf(Drawing d, bool selected)$ DrawingStroke
    +noteBoxSize(TextNote note)$ Size
  }
  CandleChartPainter ..> Drawing : paints
  CandleChartPainter ..> DrawingStyle : reads
```

`DrawingStroke` is a small record `({Color color, double width, bool dashed})` computed by a pure static helper so the
colour / width / dashed rules (including "default looks like today") are tested without reading pixels.

### Data and persistence

- Size tables (pixels), index = `sizeStep`:
  - `lineWidths = [1.2, 2.0, 3.0, 4.0]` (default step 0 = today's 1.2 px; selected adds 0.8 → today's 2 px).
  - `noteTextSizes = [10, 12, 14, 18]` (default step 1 = today's 12 px).
  - Fibonacci: minor levels keep `× 0.7` width and `0.7` alpha; the dashed joining line uses `width / 1.2` (today 1 px)
    and `0.6` alpha; level labels stay at 10 px in the style colour.
  - Note box border keeps 1 px (2 px selected), filled with the colour at 0.18 alpha; the text and the anchor dot use
    the colour.
- Drawing JSON (`drawings.<SYMBOL>`, still `"v": 1`): one optional member per drawing,
  `"style": {"c": <ARGB int>, "s": <step>}`. Written only when it differs from the default, so drawings that were never
  restyled are stored exactly as before. Reading: member missing → default; `c` not an `int` or not in
  `drawingPalette` → default colour; `s` not an `int` in 0–3 → default step; the drawing itself is always kept (edge
  case "unreadable style"). Older builds ignore the member (they read named members only) and drop it on their next
  write of that symbol, which is acceptable (spec Assumptions).
- Remembered styles: new key `drawingStyles`, `{"v": 1, "hline": {...}, "trend": {...}, "fib": {...}, "text": {...}}`
  with the same style form; a kind missing or unreadable → its default; the whole value unreadable → `null` → all
  defaults. Written by `restyleDrawing()` only when a remembered style changes.
- Equality: `style` joins `==` / `hashCode` of every kind, so `updateDrawing()` / `restyleDrawing()` with the same style
  stays a no-op.

## Impact on Existing Code

- `lib/models/drawing_style.dart` (new): `DrawingKind`, `DrawingStyle`, `drawingPalette`, `lineWidths`,
  `noteTextSizes`, JSON.
- `lib/models/drawing.dart`: `style` on `Drawing` (default `DrawingStyle.defaultFor(kind)`), `kind` getter,
  `withStyle()`, `copyWith`, `==`, `hashCode`, `toJson` / `fromJson` of all four kinds; `moveBy` / `withEnd` /
  `withText` / `withAlert` keep the style through `copyWith`.
- `lib/data/settings_store.dart`: `loadDrawingStyles()` / `saveDrawingStyles()`, key `drawingStyles`.
- `lib/state/app_state.dart`: remembered styles loaded in `load()`, `drawingStyleFor()`, `restyleDrawing()`,
  `addDrawing()` applies the remembered style.
- `lib/widgets/candle_chart.dart`: `drawingColor` / `alertColor` use split: `_colorOf()` replaced by `strokeOf()`;
  `_paintDrawing`, `_paintFib`, `_paintNote`, `_noteLabel` / `noteBoxSize` read the style; axis label colour and text
  contrast; `newDrawingStyle` parameter for the preview.
- `lib/widgets/chart_frame.dart`: no change expected (it already asks `noteSize(note)` per note); its tests gain a
  larger-text case.
- `lib/screens/chart_screen.dart`: `drawing-style` button, `_StyleSheet` (keys `style-color-<i>`, `style-size-<i>`,
  check mark on the current choice), passes `newDrawingStyle` for the active tool.
- `lib/l10n/app_strings.dart`, `app_strings_zh_hant.dart`, `app_strings_en.dart`: style button tooltip, sheet titles
  (colour, line width, text size), size step names (four, used as semantics labels / tooltips of the size buttons).
- `AlertMonitor`, `AlertsScreen`: unchanged (they use `withAlert()`, which keeps the style).
- `specs/architecture.md` and `CLAUDE.md` architecture block: the style on drawings, the new key.
- Compatibility: stored drawings without `style` read as the default and are written back unchanged until restyled.

## Test Plan

- Unit tests (`test/models/`):
  - `DrawingStyle` JSON round trip; unknown colour, step out of range, wrong types, missing member → defaults per part.
  - Every kind's JSON round trip with a style; a drawing without `style` equals the default; default style is not
    written; an unreadable style keeps the drawing.
  - `withStyle()` keeps id, points, text and alert; `moveBy` / `withEnd` / `withText` / `withAlert` keep the style.
  - `drawingPalette` has at least eight distinct colours, the drawing blue first, none equal to the chart background.
- Painter helpers (`test/widget/`): `strokeOf()` for the default style gives today's colour and widths (1.2 / 2),
  waiting alert → dashed in its own colour, triggered / off → solid; `noteBoxSize()` grows with the text size;
  axis label text contrast for white and yellow.
- Frame: `noteRect()` for an 18 px note near the right edge is shifted left; `hitDrawing()` hits the larger box.
- State / persistence (`test/state/`, `test/data/`): `restyleDrawing()` validation (unknown id, invalid style → false,
  same style → true without notify / write), notifies and writes both keys; remembered style per kind independent of
  the others and of the symbol; `addDrawing()` applies it; reload of `AppState` brings back drawing styles and
  remembered styles (SC-002, 100 drawings); `drawingStyles` corrupt / partial.
- Widget flows (`test/widget/app_flow_test.dart`): no style button without a selection or while a tool is active;
  select → style → colour → size in three taps, repainted (finder on the painter's drawings); style kept after an
  interval switch and after a restart with the same preferences; next trend line starts with the remembered style while
  a horizontal line keeps the default; restyle keeps the alert; both languages show the sheet texts.
- Paint cost (`test/widget/candle_chart_paint_test.dart`): SC-004 with 50 drawings in mixed colours and sizes.

## Open Items

None. Both items of the first draft were resolved on 2026-11-28 as proposed (see the Decision Log).

## Resolved Before Implementation

- A line's axis price label uses the line colour, with black or white text by contrast (Spec Kit research D11).
- Any restyle updates the remembered style of the drawing's kind, also for an older drawing (Spec Kit research D6).
- From `/speckit-analyze` round 1: choosing a tool clears the selection (research D7); a note's `strokeOf()` width is
  its border 1 / 2, not a line width (research D3); `setDrawingStyle()` (this document's `restyleDrawing()`) rejects an
  invalid style, as the flow's "style valid?" check already showed.

## Decision Log

Where the implementation differs from this design, and why.

- `DrawingStyle` / `DrawingKind` live in `lib/models/drawing.dart`, not a new `drawing_style.dart`: the Spec Kit plan
  is authoritative and the types are used by every drawing class.
- Names follow the Spec Kit documents: `drawingColors`, `noteFontSizes`, fields `color` / `size`, JSON
  `{"color", "size"}`, mutator `setDrawingStyle()` (this document: `drawingPalette`, `noteTextSizes`, `colorValue` /
  `sizeStep`, `{"c", "s"}`, `restyleDrawing()`).
- `DrawingTool` carries its `DrawingKind` (`tool.kind`), so the chart screen passes
  `drawingStyleFor(tool.kind)` as `CandleChart.newDrawingStyle`; not in this design.
- `addDrawing()` replaces whatever style the drawing was passed with by the remembered one of its kind; this design
  had the same rule.
- Otherwise as designed: `strokeOf()`, the Fibonacci joining line at `width / 1.2`, the axis price box in the line
  colour with `labelTextOn()` text, the dashed own-colour waiting alert with the amber axis mark.
