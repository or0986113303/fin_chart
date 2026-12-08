# Data Model: Timing Checks Run Locally Only

**Feature**: `027-local-timing-checks` | **Date**: 2026-12-08 | **Research**: [research.md](research.md)

## CheckItem `test-timing` (`scripts/check_items.sh`)

| Field | Before | After | Rule |
| --- | --- | --- | --- |
| `name` | `test-timing` | unchanged | |
| `where` | `both` | `local` | runs in `scripts/check.sh` only; not in `--ci-json` (D1) |
| `required` | `local` | unchanged | `local/test-timing` in `--required develop` and `--required main` |
| `changes` | `code` | unchanged | a documents-only commit carries the parent tree's success (021) |
| `mode` | `stream` | unchanged | |
| `log` | `test-timing-latest.log` | unchanged | |
| `command` | `bash scripts/test.sh --timing-only` | unchanged | |

Every other item: unchanged.

## Timing test file

| Before | After | Content |
| --- | --- | --- |
| `test/widget/candle_chart_paint_test.dart` | `test/widget/candle_chart_paint_perf_test.dart` | the same six tests, budgets (2 ms) and setup; only the doc comment names it a timing test |

## README check table row

| Column | Before | After |
| --- | --- | --- |
| Runs locally | yes | yes |
| Runs on GitHub | yes | no |
| Required on GitHub | `local/test-timing` (timing budgets of the owner's machine) | unchanged |
