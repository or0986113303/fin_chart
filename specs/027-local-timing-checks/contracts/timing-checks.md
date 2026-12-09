# Contract: Timing Checks Run Locally Only

**Feature**: `027-local-timing-checks` | **Data model**: [../data-model.md](../data-model.md)

| Id | Rule | Test |
| --- | --- | --- |
| T1 | `check_items.sh --list` gives `test-timing` with where `local`, required `local`, changes `code`; every other item as before (FR-001, FR-003). | `test/consistency/check_items_test.dart` (C1, added assertion) |
| T2 | `check_items.sh --ci-json` does not contain `test-timing`, so the GitHub matrix has no `ci/test-timing` job (FR-001, SC-001). | same (added assertion); the existing derived comparison; W2 of the same file checks that the workflow's matrix comes from `--ci-json` |
| T3 | `--required develop` and `--required main` are the same lists as before: `local/test-timing` in both, `ci/test-timing` in neither (FR-002, SC-003). | same (existing assertions, unchanged) |
| T4 | The README check table's `test-timing` row says runs locally yes, on GitHub no, required `local/test-timing`; the table agrees with the item list (FR-004, SC-004). | `test/consistency/check_items_test.dart` (README check table, existing comparison) |
| T5 | `scripts/test.sh --no-timing` does not select `candle_chart_paint_perf_test.dart`; `--timing-only` selects it; its six tests pass with their budgets (FR-005, SC-002). | `scripts/test_check_report.sh` (88 T1: `--no-timing` selects no `*_perf_test.dart`); that `--timing-only` selects the renamed file is shown by the `test-timing` item of `scripts/check.sh` running its six tests (tasks T008, T009); the file listings of tasks T006 / T008 supplement them |
| T6 | No assertion of the six moved tests changes; the assertion report lists none (FR-005, FR-007). | `scripts/assertion_report.sh` (part of `scripts/check.sh`) |

## Not in scope

Changing any timing budget, moving other tests, changing where any other item runs, GitHub's branch protection.
