# Feature Specification: Timing Checks Run Locally Only

**Feature Branch**: `027-local-timing-checks`

**Created**: 2026-12-08

**Status**: Implemented

**Input**: User description: "Run the test-timing check item locally only and report it (drop the ci/test-timing job on
GitHub; local/test-timing stays required), and move the timing cases of test/widget/candle_chart_paint_test.dart into a
*_perf_test.dart file so they run alone in the timing run". The owner asked whether `ci/test-timing` could run locally
and only be reported (in Traditional Chinese, 2026-12-08), then chose to do both parts.

## Background

The check flow of 020 / 021 runs every check item on every commit on the owner's machine (reported to GitHub as
`local/<item>`) and most items again on GitHub (`ci/<item>`). The timing tests (`*_perf_test.dart`, the `test-timing`
item) compare paint and frame times with budgets measured on the owner's machine; only `local/test-timing` is required.
On GitHub's shared runners those times vary widely: `ci/test-timing` failed on PR #6 and PR #7 (017's watchlist icon
case) and was still running when PR #8 was merged, leaving every recent pull request "unstable" without telling anything
new, since the required local run had already passed.

Separately, `test/widget/candle_chart_paint_test.dart` holds six paint-time cases (009, 011, 012, 013, 026) but is not
named as a timing test, so it runs among a thousand other tests in parallel instead of alone. On 2026-12-08 011's
Fibonacci case failed one full check by 7 µs (2007 of 2000 µs) under that load while it takes about 630 µs alone; a rerun
without any change passed.

## User Scenarios & Testing *(mandatory)*

The users are the owner and the automated check flow: commits on the owner's machine and pull requests on GitHub.

### User Story 1 - Pull requests are not held up by GitHub timing runs (Priority: P1)

The owner opens a pull request; GitHub runs every check item except the timing tests, the timing tests' result comes
from the owner's machine, and the pull request shows green when the required checks are green.

**Why this priority**: it is the request itself: a check that cannot fail usefully on GitHub's runners only adds noise
and waiting.

**Independent Test**: list the items GitHub runs and the required checks of `develop` and `main`: `test-timing` is in
neither GitHub's list nor its required contexts, `local/test-timing` is still required.

**Acceptance Scenarios**:

1. **Given** a pull request into `develop`, **When** GitHub runs its checks, **Then** there is no `ci/test-timing` job
   and no `ci/test-timing` status.
2. **Given** a commit on the owner's machine, **When** the pre-commit check runs, **Then** the timing tests run as
   before and their result is recorded and reported as `local/test-timing` on push.
3. **Given** the protection of `develop` and `main`, **When** it is compared with the plan, **Then** `local/test-timing`
   is required as before and nothing else about the required checks changes.
4. **Given** the item list, the GitHub workflow, the protection plan and the README's check table, **When** the
   consistency checks run, **Then** they agree that `test-timing` runs locally only.

---

### User Story 2 - Paint-time cases run alone (Priority: P2)

The paint-time cases of the chart painter are measured in the quiet timing run, alone, like every other timing test,
so a busy machine no longer fails them.

**Why this priority**: the second half of the request; it removes the one known source of false failures in the
regular test run.

**Independent Test**: run the regular tests: none of the paint-time cases runs; run the timing tests alone: all six run
with their budgets unchanged.

**Acceptance Scenarios**:

1. **Given** the regular test run (`test` item), **When** it runs, **Then** none of the six paint-time cases is part of
   it.
2. **Given** the timing run (`test-timing` item), **When** it runs, **Then** the six cases run in it, one file at a
   time, with the same budgets and assertions as before.
3. **Given** the documents that name the cases' file, **When** they are read after the change, **Then** they name the
   new file.

### Edge Cases

- A pull request opened before the change: its old `ci/test-timing` status stays on that head; it is not required, so
  it never blocks a merge.
- The verifier of pushed heads (020) compares only required checks; dropping a non-required GitHub job changes nothing
  it checks.
- A commit that changes only documents carries the parent tree's recorded `test-timing` success as before (021).
- The timing run takes a few seconds longer with six more cases; the regular run is correspondingly shorter.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The `test-timing` check item MUST run on the owner's machine only: GitHub MUST NOT run a `ci/test-timing`
  job, and no GitHub workflow may produce a `ci/test-timing` status.
- **FR-002**: `local/test-timing` MUST stay a required check of `develop` and `main`, run on every commit that changes
  code, and be reported on push exactly as before.
- **FR-003**: Every other check item MUST keep where it runs and what is required.
- **FR-004**: The item list, the GitHub workflow matrix, the planned branch protection, the README's check table and
  the consistency tests that compare them MUST agree with FR-001 to FR-003.
- **FR-005**: The six paint-time cases of the chart painter MUST move into a timing test file (named as the timing run
  selects them) with their budgets, setup and assertions unchanged, and MUST NOT run in the regular test run.
- **FR-006**: Documents that name where those cases live or where `test-timing` runs (`CLAUDE.md`, `README.md`,
  `specs/architecture.md` where it applies) MUST be updated.
- **FR-007**: The changed consistency assertions MUST be the owner-approved ones of this feature and be listed in its
  documents (Constitution III: a check's scope changes only with the owner's approval).

### Key Entities

- **Check item `test-timing`**: where it runs (local and GitHub → local only), what is required (local, unchanged),
  which changes it checks (code, unchanged).
- **Paint timing cases**: six tests with budgets of 2 ms per paint, moved from the regular suite to the timing suite.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A pull request opened after the change shows no `ci/test-timing` status, and with every other required
  check green it is mergeable without an "unstable" state caused by timing tests.
- **SC-002**: 100 % of the paint-time cases run in the timing run and 0 % in the regular run, with the same budgets.
- **SC-003**: The required checks of `develop` and `main` are exactly the same as before the change.
- **SC-004**: The consistency checks pass with the new item settings and fail if `test-timing` is put back on GitHub.

## Assumptions

- The timing budgets belong to the owner's machine (README: "timing budgets of the owner's machine"); GitHub's timing
  results were informational and are not replaced by anything on GitHub.
- The six cases in `candle_chart_paint_test.dart` are all timing cases; the whole file moves (no functional case is
  left behind to keep in the regular run).
- The owner's request to make `test-timing` local only is the approval Constitution III asks for to change the
  consistency assertions about it; the exact changes are listed in the plan and shown before implementation.
- No change to GitHub's branch protection is needed: `ci/test-timing` was never required.
