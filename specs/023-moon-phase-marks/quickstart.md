# Quickstart: Moon Phase Marks

**Feature**: `023-moon-phase-marks` | **Contract**: [contracts/moon-phase-marks.md](contracts/moon-phase-marks.md)

## Automated validation (the proof)

| What | Command | Expected |
| --- | --- | --- |
| Computation against the recorded table (C1–C5) | `scripts/test.sh test/models/moon_phase_test.dart` | all pass |
| Marks, geometry and painting (M1–M7) | `scripts/test.sh test/widget/moon_phase_marks_test.dart` | all pass |
| Setting, legend and flows (S1–S5, L1–L4) | `scripts/test.sh test/widget/moon_phase_flow_test.dart test/state test/data/settings_store_test.dart` | all pass |
| Frame cost (M8) | `scripts/test.sh test/widget/moon_phase_perf_test.dart` | all pass |
| Everything, integration tests included | `scripts/check.sh` | every item passes; the assertion report lists no changed assertion outside this feature |

## Manual supplement (never the only check)

1. Start the web build ("Web (no debugging, reload-safe)") and open BTCUSDT on `1d`.
2. Open the indicators sheet, turn on "Moon phases" (Traditional Chinese: the `moonPhasesTitle` text of
   `AppStringsZhHant`): small circles appear along the bottom of the price pane, filled at new moons, rings at full
   moons, about every two weeks; the next ones appear in the empty area when the chart is dragged left of the newest
   candle.
3. Long-press a candle under a mark: the legend names the phase and its moment in UTC; compare it with a published
   calendar of moon phases.
4. Open ETHUSDT on `4h`: the marks are there too. Restart the app: still on. Turn the switch off: every chart is as
   before.
5. Drag the price pane down (022): the marks stay at the bottom edge.
