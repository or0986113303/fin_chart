# Quickstart: Vertical Line Drawing Tool

**Feature**: `026-vertical-line-tool` | **Contract**: [contracts/vertical-line.md](contracts/vertical-line.md)

## Automated validation (the proof)

| What | Command | Expected |
| --- | --- | --- |
| Model (V1–V3) | `scripts/test.sh test/models/drawing_test.dart` | all pass |
| Geometry (G1–G3) | `scripts/test.sh test/widget/chart_frame_test.dart` | all pass |
| Painting (P1–P6) | `scripts/test.sh test/widget/vertical_line_test.dart` | all pass |
| Flows (F1–F9) | `scripts/test.sh test/widget/vertical_line_flow_test.dart test/widget/app_flow_test.dart test/state test/data/settings_store_test.dart test/l10n` | all pass |
| Paint cost (M1) | `scripts/test.sh --timing-only` | all pass (timing tests decide their budget only when run alone) |
| Everything, integration tests included | `scripts/check.sh` | every item passes; the assertion report lists no changed assertion outside this feature |

## Manual supplement (never the only check)

1. Start the web build ("Web (no debugging, reload-safe)") and open BTCUSDT on `1h`.
2. Tap the vertical line tool (after the text tool), then a candle: a line stands at that candle's start through every
   pane, its time in a box on the time axis.
3. Switch to `1d` (the line inside a daily candle) and `15m` (on a candle start); restart: still there.
4. Tap the line in the volume pane: selected; drag it there: it jumps candle by candle. Drag the volume pane elsewhere:
   the chart pans.
5. Change its colour and size; place another line: it starts with that style. Delete it.
6. Narrow the browser to 360 px, select a horizontal line: the drawing row fits.
