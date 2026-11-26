# Contract: Fibonacci Retracement and Text Notes

**Feature**: [../spec.md](../spec.md) | **Data model**: [../data-model.md](../data-model.md)

Extends `specs/009-chart-drawings-alerts/contracts/drawings-alerts.md`; everything not named here keeps that contract.

## Pure functions and models

| Function / member | Contract |
| --- | --- |
| `FibRetracement.levels` | eleven ratios in `fibRatios` order, `price = second.price + r × (first.price − second.price)`; non-positive prices left out; never reorders `first` / `second` |
| `FibRetracement.isValid` | valid prices and different moments |
| `TextNote.isValid` | valid price, trimmed text not empty, at most 100 characters (`package:characters`) |
| `Drawing.fromJson()` | reads `hline`, `trend`, `fib`, `text`; anything else → `null`; never throws |
| `alertLevel(LineDrawing, DateTime)` | unchanged results |
| `formatRatio(double)` | `0`, `0.236`, `0.382`, `0.5`, `0.618`, `0.786`, `1`, `1.618`, `2.618`, `3.618`, `4.618` |
| `hitDrawing()` | returns `(id, end)`: `end` 0 / 1 for Fibonacci points, `null` for a level, the joining line or a note; 12 px; last drawn first |

## CandleChart (`lib/widgets/candle_chart.dart`)

| Input | Behaviour |
| --- | --- |
| `tool: DrawingTool.fib` | first tap on the price pane sets the first point; a preview of all levels follows the pointer; the second tap at a different moment calls `onPlace(FibRetracement)` (id `''`); a second tap at the same moment keeps waiting |
| `tool: DrawingTool.text` | a tap on the price pane calls `onPlaceNote(ChartPoint)`; nothing else changes |
| tool change, `viewResetCount` change | drops a pending first point (trend and Fibonacci) |
| `tool: null` | unchanged: tap selects (`onSelect`), a drag starting on the selected drawing moves it (`onMove` at the end, only when valid and changed): a Fibonacci end, a whole Fibonacci retracement, a note |

## ChartScreen (`lib/screens/chart_screen.dart`)

| Key | Shown | Action |
| --- | --- | --- |
| `tool-fib` | always | toggles `DrawingTool.fib` (tooltip `toolFibonacci`) |
| `tool-text` | always | toggles `DrawingTool.text` (tooltip `toolText`) |
| `drawing-alert` | a `LineDrawing` is selected | unchanged alert sheet |
| `drawing-edit` | a `TextNote` is selected | note dialog with the current text; save → `updateDrawing()` |
| `drawing-delete` | any drawing is selected | unchanged |
| `note-dialog` | after `onPlaceNote` or `drawing-edit` | title `noteAddTitle` / `noteEditTitle` |
| `note-field` | in the dialog | multi-line, `maxLength` 100 with counter, hint `noteHint` |
| `note-save` | in the dialog | enabled only when the trimmed text is not empty; stores the trimmed text; puts the tool away |
| `note-cancel` | in the dialog | closes without change; puts the tool away |

## AppState (`lib/state/app_state.dart`)

| Member | Contract |
| --- | --- |
| `setAlert()`, `deleteAlert()`, `updateAlert()` | `false` without notifying or writing for a drawing that is not a line |
| `alertDrawings` | lines with an alert only |
| `addDrawing()`, `updateDrawing()`, `removeDrawing()` | accept all four kinds (validity through `isValid`) |

## AppStrings (`lib/l10n/app_strings.dart`; zh-Hant and en, FR-010)

| Member | Use | en |
| --- | --- | --- |
| `toolFibonacci` | Fibonacci tool tooltip | Fibonacci retracement |
| `toolText` | text tool tooltip | Text |
| `noteAddTitle` | dialog title when placing | Add text |
| `noteEditTitle` | dialog title when editing, edit button tooltip | Edit text |
| `noteHint` | text field hint | Enter text |

The Traditional Chinese texts live only in `lib/l10n/app_strings_zh_hant.dart` (the language check rejects CJK
elsewhere). `cancel`, `save` and `deleteDrawing` are reused. Note texts and ratio labels are not translated.

## SettingsStore (`lib/data/settings_store.dart`)

Unchanged code; `drawings.<SYMBOL>` entries of types `fib` and `text` as in the data model.
