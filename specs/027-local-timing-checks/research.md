# Research: Timing Checks Run Locally Only

**Feature**: `027-local-timing-checks` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

## D1. One field of the item list

**Decision**: in `scripts/check_items.sh` the `test-timing` line changes its "where" field from `both` to `local`
(`test-timing|local|local|code|stream|test-timing-latest.log|bash scripts/test.sh --timing-only`). Nothing else in the
line changes.

**Rationale**: the item list is the single source of the local run, the GitHub matrix, the reports and the protection
(020). `.github/workflows/checks.yml` builds its matrix from `check_items.sh --ci-json`, which lists only `ci` and `both`
items, so the job disappears without touching the workflow; `--required develop|main` already names only
`local/test-timing` (its "required" field is `local`), so the protection plan and GitHub's protection stay as they are;
`scripts/check.sh` runs every item whose "where" is `local` or `both`, so the local run is unchanged. `added-checks-time`,
`integration-device`, `integration-web` and `github-settings` already use `local`.

**Alternatives considered**: keeping the job and marking it `continue-on-error` (the status still appears and still
reads as failed); removing the timing tests from `--ci-json` by a special case (a second rule next to the item list).

## D2. Consistency tests: added assertions only

**Decision**: `test/consistency/check_items_test.dart` gains assertions, none is changed or removed:

- in "the timing tests and web integration are not required on GitHub" (C1): `expect(byName['test-timing']!.where,
  'local')` next to the existing `required` assertion;
- in "--ci-json lists the ci and both items, never ci-pr-develop" (C1): `expect(names, isNot(contains('test-timing')))`,
  next to the existing `integration-web` line, with a comment naming the owner's decision of 2026-12-08 (027).

The README check table test (D1 of 020) already compares each row with the item list; the `test-timing` row's "Runs on
GitHub" cell changes from `yes` to `no`, which that test then requires (SC-004: putting the item back on GitHub fails
both the C1 assertions and the README comparison).

**Rationale**: Constitution III; the owner's request approves narrowing where the item runs, and adding assertions
makes the decision hard to undo by accident. No existing assertion needs to change because none states that
`test-timing` runs on GitHub (the `--ci-json` test derives its expectation from the list).

## D3. The paint timing cases: rename the file

**Decision**: `git mv test/widget/candle_chart_paint_test.dart test/widget/candle_chart_paint_perf_test.dart`, content
unchanged except the file's doc comment, which states that it is a timing test run alone.

**Rationale**: all six tests of the file are paint-time comparisons (SC-002 of 009 and 011, SC-004 of 012 and 013,
SC-003 of 026); `scripts/test.sh` selects timing tests by the `*_perf_test.dart` name (`--timing-only` runs them one file
at a time with `--concurrency=1`, `--no-timing` leaves them out, 018). A rename keeps the history (`git log --follow`)
and every case, budget and assertion; the assertion report compares content, so it shows the file as moved without a
changed assertion.

**Alternatives considered**: splitting the file (no functional case to keep in the regular run); a tag-based selection
(a second selection rule beside the name).

## D4. Documents

- `README.md`: the check table row of `test-timing` ("Runs on GitHub": no; required stays `local/test-timing`).
- `CLAUDE.md`: the test layout entry `widget/candle_chart_paint_test.dart` → `widget/candle_chart_paint_perf_test.dart`
  (and that it is a timing test); the "Full check" row and the check items list need no change (they do not say where
  `test-timing` runs).
- `specs/architecture.md`: the Decision Log entry of 027; no diagram names where `test-timing` runs.
- Earlier feature documents (009, 011, 020, 021, 026) stay as written: they record their own time.

## D5. Effect on GitHub and the verifier

- After the merge GitHub stops creating `ci/test-timing`; old heads keep their old status (not required).
- `tool/verify_checks.dart` judges required contexts only (020 V2–V3) and needs no change.
- The `checks.yml` jobs other than the matrix are untouched; `ci/session-log` is unchanged.

## D6. Tests and wrappers

- `test/consistency/check_items_test.dart`: D2's assertions (written first; they fail until D1's change).
- `test/consistency/readme_test.dart` / the README table comparison: pass after the README row changes.
- `scripts/test.sh --no-timing` / `--timing-only`: the renamed file appears only in the timing run (checked by listing
  the files each mode selects, quickstart).

No new thin wrapper; no new package.
