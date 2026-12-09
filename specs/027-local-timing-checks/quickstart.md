# Quickstart: Timing Checks Run Locally Only

**Feature**: `027-local-timing-checks` | **Contract**: [contracts/timing-checks.md](contracts/timing-checks.md)

## Automated validation (the proof)

| What | Command | Expected |
| --- | --- | --- |
| Item settings, GitHub list, required checks, README table (T1–T4) | `scripts/test.sh --consistency` | all pass |
| `test-timing` not on GitHub (T2) | `scripts/check_items.sh --ci-json` | the list has no `test-timing` |
| Required checks unchanged (T3) | `scripts/check_items.sh --required develop` | still contains `local/test-timing`, not `ci/test-timing` |
| Paint cases in the timing run (T5) | `scripts/test.sh --timing-only` | `candle_chart_paint_perf_test.dart` runs and passes |
| Everything, integration tests included (T6) | `scripts/check.sh` | every item passes; the assertion report lists no changed assertion |

## On GitHub (after the pull request is opened)

The pull request's checks list no `ci/test-timing`; `local/test-timing` is reported by the push (never the only
check of anything: T2 and T3 are checked locally above).
