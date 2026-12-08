# Format Comparison: Timing Checks Run Locally Only

- Feature: `specs/027-local-timing-checks/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/timing-checks.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature; short for a small change)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| No GitHub timing job (FR-001) | found (D1, T2) | found | |
| Required local run unchanged (FR-002, SC-003) | found (T3) | found | |
| Other items unchanged (FR-003) | found (T1) | found | |
| Consistency and README agree (FR-004) | found (D2, T1, T4) | found | |
| Paint cases in the timing run, unchanged (FR-005) | found (D3, T5, T6) | found | |
| Added assertions, none loosened (FR-007) | found, listed (D2) | "assert the new setting" | Spec Kit names the two assertions |
| Old pull requests' statuses, the verifier | found (D5, edge cases) | missing | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| How to drop the GitHub job | one field of the item list | same (option A) | no | |
| Paint cases | rename to `*_perf_test.dart` | same | no | |

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `scripts/check_items.sh` | yes | yes | yes (one field) |
| `test/widget/candle_chart_paint_test.dart` → `_perf_test.dart` | yes | yes | yes (git rename; a doc comment added) |
| `test/consistency/check_items_test.dart` | yes (two assertions) | yes | yes (the two assertions, nothing else) |
| `README.md`, `CLAUDE.md` | yes | yes | yes |
| `specs/architecture.md`, `specs/README.md` | yes | no | yes |
| `.github/workflows/checks.yml` | no (reads `--ci-json`) | no | no |

## Effort

- Time or size of each format: Spec Kit five short documents; legacy one page.
- Issues found by `/speckit-analyze` (first round, 2026-12-08; three, all low, all fixed): C1 the contract did not name
  the existing automated checks (W2 for the workflow matrix, `scripts/test_check_report.sh` for the timing selection);
  U1 the `git mv` of a Dart file against CLAUDE.md item 6 (mitigated by the following Edit and the analysis server
  restart note); B1 SC-003 wording. The legacy document caught none of them. Second round: C2 the fix of C1 claimed
  that `scripts/test_check_report.sh` also checks the `--timing-only` selection (it checks `--no-timing` only); fixed
  by naming the `test-timing` item's run as the proof. Third round clean.

- Implementation (2026-12-08): 14 tasks, no rework; every check passed first time (T005, T009). The assertion report
  lists no changed assertion (the rename is seen as a move). Alone, 011's Fibonacci case adds 642 us of its 2 000 us
  budget (about 1 600-2 000 us among the other tests before).

## Verdict

Both formats predicted the same, small scope, and the implementation matched it file for file. The Spec Kit documents
added what the legacy page left implicit: the exact assertions to add, that the workflow needs no change because W2
already ties its matrix to `--ci-json`, and the effect on old pull requests and the verifier. For a change this small
the legacy page was enough to implement from; the analysis rounds mostly sharpened which existing tests prove what.
