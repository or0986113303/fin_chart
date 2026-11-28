# Quickstart: Fibonacci Retracement and Text Notes

**Feature**: [spec.md](spec.md) | **Contract**: [contracts/drawing-tools.md](contracts/drawing-tools.md)

## Prerequisites

- Branch `011-fibonacci-text-drawings`, `scripts/install_dev_config.sh` run (hooks).
- Web: `flutter run -d web-server --web-port 8080`, opened in a Windows browser. Android: the "Android emulator (debug)"
  or "Android device (debug)" configuration in VS Code.

## Automated checks

```bash
scripts/check.sh                       # analyzer, all tests, language check, reports
scripts/test.sh test/models            # FibRetracement / TextNote model and JSON
scripts/test.sh test/widget            # hitDrawing, paint cost (SC-002), app flows
```

Expected: zero analyzer issues, all tests pass; the assertion report lists no changed or removed existing assertion;
the lock file report shows `characters` turned from transitive into a direct dependency at the same version.

## Manual validation

Supplement only (Constitution II): every step is covered by automated tests: `test/models/drawing_test.dart`
(levels, note validity), `test/widget/chart_frame_test.dart` (hit tests, note boxes), `test/widget/app_flow_test.dart`
(tools, note dialog, persistence, alert list) and the paint test; the real data behind the chart runs in the `market`
group of `scripts/integration_test.sh` (014).

Run on the web and on Android.

1. Open BTCUSDT 1h. The tool row shows four tools; the Fibonacci and text tools have tooltips in Traditional Chinese
   (and in English after switching the language).
2. Choose the Fibonacci tool, tap a swing low, move the finger or mouse (the preview shows all eleven levels), tap a
   swing high. Expected: levels from 0 at the high to 1 at the low, extension levels 1.618–4.618 below the low as far as
   their prices are above zero; every label reads `<ratio> (<price>)` and stays readable at the plot edges.
3. Tap the Fibonacci retracement to select it: handles at both points, no alert button. Drag one handle: the levels
   follow. Drag a level: the whole drawing moves.
4. Switch to 4h and 1d, zoom and scroll: the drawing stays at the same moments and prices; the visible price range is
   not widened by far extension levels.
5. Choose the text tool and tap the chart: the dialog opens with the keyboard (Android) or focus (web). Save is disabled
   while the text is empty or spaces; type more than 100 characters: input stops at 100 and the counter shows `100/100`.
   Type `breakout` and save: the note appears at the tapped place.
6. Put a note near the right edge: the box stays left of the price axis. Type a note with a line break: two lines.
7. Select the note: edit and delete buttons, no alert button. Edit to `false breakout` and save; edit again and cancel:
   the text stays `false breakout`. Drag the note to another place.
8. Reload the page (web) or restart the app (Android): all drawings are back; ETHUSDT shows none of them.
9. Open the alert list: only line alerts are listed, never a Fibonacci retracement or a note.
10. Delete the Fibonacci retracement and the note: gone after a reload.
