# Quickstart: Vertical Date Lines

**Feature**: `025-vertical-date-lines` | **Contract**: [contracts/date-lines.md](contracts/date-lines.md)

## Automated validation (the proof)

| What | Command | Expected |
| --- | --- | --- |
| Period starts (D1–D5) | `scripts/test.sh test/models/date_period_test.dart` | all pass |
| Lines, geometry and painting (P1–P6) | `scripts/test.sh test/widget/date_lines_test.dart` | all pass |
| Setting and flows (S1–S6) | `scripts/test.sh test/widget/date_lines_flow_test.dart test/state test/data/settings_store_test.dart test/l10n` | all pass |
| Paint cost (M1) | `scripts/test.sh --timing-only` | all pass (timing tests decide their budget only when run alone) |
| Everything, integration tests included | `scripts/check.sh` | every item passes; the assertion report lists no changed assertion outside this feature |

## Manual supplement (never the only check)

1. Start the web build ("Web (no debugging, reload-safe)") and open BTCUSDT on `1h`.
2. Open the indicators sheet and turn on "Date lines" (Traditional Chinese: the `dateLinesTitle` text of
   `AppStringsZhHant`): faint dashed vertical lines appear at every 00:00 UTC, through the price pane and every
   sub-pane; drag left of the newest candle and the next midnight shows in the empty area.
3. Switch to `4h` (Mondays), `1d` (the 1st of each month) and `1w` (January 1st, inside a weekly candle).
4. Turn on moon phases too: the marks stay on top of the lines. Drag the price pane down (022): the lines still span
   the whole pane.
5. Open another symbol and market: the lines are there. Restart the app: still on. Turn the switch off: every chart is
   as before.
