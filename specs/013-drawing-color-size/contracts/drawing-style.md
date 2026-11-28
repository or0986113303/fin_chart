# Contract: Drawing style (013)

## UI

| Element | Key | Shown when | Behaviour |
| --- | --- | --- | --- |
| Style button (tooltip `drawingStyleTooltip`) | `drawing-style` | a drawing is selected (choosing a tool clears the selection, so never with an active tool) | opens the style sheet |
| Style sheet (title `drawingStyleTitle`) | `style-sheet` | after the button | stays open until dismissed; each choice applies at once |
| Colour swatch `i` (0–8, semantics `drawingColorOption(i + 1)`) | `style-color-<i>` | in the sheet | `setDrawingStyle(..., color: drawingColors[i])`; the current colour is marked |
| Size choice `i` (0–3, semantics `drawingSizeOption(i + 1)`) | `style-size-<i>` | in the sheet | `setDrawingStyle(..., size: i)`; a line of that width, or "Aa" at that text size for a note; the current size is marked |
| Row labels | — | in the sheet | `drawingColorLabel`; `drawingWidthLabel` for lines and Fibonacci, `drawingTextSizeLabel` for notes |

New `AppStrings` members (both languages): `drawingStyleTooltip`, `drawingStyleTitle`, `drawingColorLabel`,
`drawingWidthLabel`, `drawingTextSizeLabel`, `drawingColorOption(int)`, `drawingSizeOption(int)`.

## Painting

| Drawing | Colour | Width / size | Dashed |
| --- | --- | --- | --- |
| Horizontal / trend line | `style.color` | `lineWidths[style.size]`, +0.8 when selected | when the alert is waiting |
| Fibonacci levels | `style.color` (minor levels 70 % alpha) | major `lineWidths[size]` (+0.8 selected), minor 0.7 of it | — |
| Fibonacci joining line | `style.color` at 60 % alpha | `lineWidths[size] / 1.2` (1 at the default, as today) | always, as today |
| Fibonacci labels | `style.color` | 10 pt, as today | — |
| Text note | text, border, fill (18 %), dot in `style.color` | text `noteFontSizes[style.size]`; border 1, 2 when selected | — |
| Axis price label (horizontal line) | box in `style.color`; text black or white by `labelTextOn(style.color)` (white for the default blue) | — | — |
| Axis alert mark (horizontal line) | amber while waiting, white otherwise (unchanged) | — | — |
| Preview of an unfinished trend line / Fibonacci | `CandleChart.newDrawingStyle` (the remembered style of the active tool's kind) | as for the placed drawing | — |

## Stored data

```json
{"id": "d3", "type": "trend", "a": {...}, "b": {...}, "style": {"color": 4293467747, "size": 2}}
```

`style` absent → the kind's default. `drawingStyles` = `{"v": 1, "<kind>": {"color": int, "size": int}, ...}`.
