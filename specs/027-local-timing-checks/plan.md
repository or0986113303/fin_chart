# Implementation Plan: Timing Checks Run Locally Only

**Branch**: `027-local-timing-checks` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/027-local-timing-checks/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Change the `test-timing` item's "where" field from `both` to `local` in `scripts/check_items.sh`: GitHub's matrix (built
from `--ci-json`) loses the `ci/test-timing` job, while the local run, the `local/test-timing` report and the required
checks stay as they are. Rename `test/widget/candle_chart_paint_test.dart` to `candle_chart_paint_perf_test.dart` so its
six paint-time cases run alone in the timing run. Consistency tests gain assertions that pin both; the README check
table and `CLAUDE.md` follow.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), Bash (check scripts), GitHub Actions (unchanged workflow)

**Primary Dependencies**: none new

**Storage**: N/A

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check + integration)

**Target Platform**: the owner's machine (WSL) and GitHub Actions

**Project Type**: development tooling of the Flutter project

**Performance Goals**: none new; the six cases keep their 2 ms budgets

**Constraints**: required checks unchanged; no assertion loosened (Constitution III)

**Scale/Scope**: one line of `scripts/check_items.sh`, one renamed test file, two added assertions, `README.md`,
`CLAUDE.md`, `specs/architecture.md` (decision log)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec on `027-local-timing-checks`; Design Delta below; the design summary (one item field, two added assertions, the renamed timing file) was confirmed by the owner on 2026-12-08 by going on to `/speckit-tasks` |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); development tooling that calls external tools or services has script tests with fake tools plus automated verification against the real service where one exists; manual checks only supplement | pass: T1–T6 of [contracts/timing-checks.md](contracts/timing-checks.md) map every FR / SC to the consistency tests, the item runs or the assertion report; the GitHub side (no `ci/test-timing` status) follows from `--ci-json`, which is tested; no wrapper |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass with the owner's approval: a check item stops running on GitHub (owner's request of 2026-12-08); its required local run, every budget and every assertion stay; two assertions are added (research D2); the six paint cases move from the regular to the timing run unchanged |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A |

Re-check after Phase 1: unchanged, pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (check flow, Decision Log), `specs/020-github-ci-checks/` (item list,
matrix, required checks, verifier), `specs/021-commit-checks-by-change/` (`changes`, consistency item),
`specs/018-more-market-sources/` research (timing tests run alone), `README.md` check table

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `test-timing` runs locally and on GitHub; only the local result is required | runs locally only | `scripts/check_items.sh` (one field) |
| Flows | push → `local/test-timing` reported; GitHub matrix job `ci/test-timing` (informational) | push → `local/test-timing` reported; no GitHub job | none in code: the workflow reads `--ci-json` |
| Classes / files | `candle_chart_paint_test.dart` in the regular run | `candle_chart_paint_perf_test.dart` in the timing run | rename; doc comment |
| Stored data | none | none | none |

**Conflicts with the current design**: none. 020 research made the timing item's GitHub run informational from the
start; this removes it.

**`specs/architecture.md` update required**: yes, the Decision Log only (no diagram states where `test-timing` runs).
`README.md`: the check table row. `CLAUDE.md`: the test layout entry of the renamed file. `specs/README.md`: the 027
entry.

## Project Structure

### Documentation (this feature)

```text
specs/027-local-timing-checks/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── timing-checks.md
├── checklists/
│   └── requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents" (short: a small change)
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
scripts/check_items.sh                               # test-timing: where both → local
test/consistency/check_items_test.dart               # two added assertions (T1, T2)
test/widget/candle_chart_paint_test.dart             # renamed to ↓
test/widget/candle_chart_paint_perf_test.dart        # same six tests (T5)
README.md                                            # check table row (T4)
CLAUDE.md, specs/architecture.md, specs/README.md    # documents
```

**Structure Decision**: no new file except the renamed test; the item list stays the single source (research D1).

## Complexity Tracking

No constitution violations (the Constitution III change is the owner's approved request; nothing is loosened).
