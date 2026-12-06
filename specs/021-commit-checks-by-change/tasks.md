---

description: "Tasks of 021-commit-checks-by-change (fin_chart override template)"
---

# Tasks: Commit Checks Chosen by the Kind of Change

**Input**: Design documents from `/specs/021-commit-checks-by-change/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/commit-checks.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no wrapper (plan.md Constitution Check).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Development tooling: `scripts/`, `dev_config/git/hooks/`, `test/consistency/`, `test/tool/` at repository root
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow); moving a test file means
  writing it at the new path with Write and removing the old path with `git rm`

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- `scripts/check.sh` includes the integration tests (emulator and headless Chrome), and the pre-commit
  hook runs it for every commit; its per-item results are reported to GitHub on push and are required
  for every pull request into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

## Order Note

User Story 3 (the consistency item) is implemented **before** User Story 1: once documents-only commits carry the `test`
item, the tests that compare documents with code must already run as their own item, or a commit between the two would
carry them unchecked (research D5). The phases therefore run US3 → US1 → US2.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: The rule change the feature needs before any implementation commit

- [X] T001 Amend the constitution through `/speckit-constitution` (owner approved on 2026-12-02, plan.md Complexity Tracking): in `.specify/memory/constitution.md` Development Workflow, replace "Every commit runs the full check and the integration tests" with: every commit runs every check item that applies to what it changes (documents = `.md` files, code = everything else), and carries the parent tree's recorded success for an item only when the commit leaves every kind it checks unchanged; manual runs and GitHub run every item; version 2.2.0 → 2.3.0 (MINOR) with the Sync Impact Report
- [X] T002 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The `changes` field of every check item (data-model.md "Check item"), with no behaviour change yet

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T003 [P] Script tests first in `scripts/test_check_report.sh`: rewrite every fixture line of the `items` helper calls to the format `name|where|required|changes|output|log|command` (data-model.md `CheckItem.changes`; use `code` unless a case needs another value); case 28 expects the `--list` line `analyze	both	both	code	analyze-latest.log	capture	…`; new case: a fixture item with `changes` outside {documents, code, both} makes `scripts/check_items.sh --list` exit non-zero naming the item (contract L1)
- [X] T004 [P] Dart tests first in `test/tool/check_items_test.dart`: `CheckItem` gains `changes` (seven fields, `hasLength(7)`); group C2 checks `changes` ∈ {documents, code, both} for every item, and that the only local item whose `changes` is not code is `language` (both) (data-model.md `CheckItem.changes`, contract L1–L2; T010 extends this to `language` and `consistency`, SC-001); the README table test (D1) expects a column "Checks changes to" whose cell is `documents`, `code` or `documents and code` per item (contract L3)
- [X] T005 Add the `changes` field to `scripts/check_items.sh`: header comment documents it; every item line gets its value from data-model.md "Check item" (`language` both, `session-log` documents, the rest code); `--list` prints it as the fourth column; an item without a valid value makes `--list` fail with the item's name (data-model.md `CheckItem.changes`)
- [X] T006 Read the new column in `scripts/check.sh` (`while IFS=$'\t' read -r name where _required changes log output command`), store it per item; no behaviour change yet
- [X] T007 Add the column "Checks changes to" to the check table in `README.md` ("Checks: local and on GitHub"), one cell per item matching `--list`
- [X] T008 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: every item states its kinds; every run still runs every item

---

## Phase 3: User Story 3 - The consistency check is its own item (Priority: P2, implemented first)

**Goal**: `readme_test`, `check_items_test` and `integration_manifest_test` run as the `consistency` item for every kind of
commit, locally and on GitHub, and are required on `develop` and `main` (FR-007, FR-008; research D5, D8)

**Independent Test**: `scripts/check_items.sh --list` names `consistency`; `scripts/check.sh --only consistency` runs
exactly `test/consistency/`; `scripts/check.sh --only test` no longer runs those files; the planned protection requires
`local/consistency` and `ci/consistency`

### Tests for User Story 3

- [X] T009 [US3] Move the three tests to `test/consistency/`: write `test/consistency/readme_test.dart`, `test/consistency/check_items_test.dart` and `test/consistency/integration_manifest_test.dart` with Write (same content; header comments name the new folder; the relative import `../../integration_test/src/manifest.dart` stays), then `git rm` the old paths under `test/tool/`; one Write per file per message
- [X] T010 [US3] Tests first in `test/consistency/check_items_test.dart`: group C1 expects `consistency` right after `test-timing` with where both, required both, changes both, command `bash scripts/test.sh --consistency`, log `consistency-latest.log`; the C2 assertion of T004 becomes "the only local items whose `changes` is not code are `language` and `consistency`" (SC-001); the protection group expects `local/consistency` and `ci/consistency` among the planned contexts of `develop` and `main` (data-model.md "Check item", contract L2, P4)
- [X] T011 [US3] Tests first in `test/consistency/readme_test.dart`: README names `scripts/test.sh --consistency` and the folder `test/consistency/`, and every option README names for `scripts/test.sh` exists in its usage comment; and in `scripts/test_check_report.sh` (new section "021 test modes"): a copy of `scripts/test.sh` and `scripts/_env.sh` in a throwaway folder with fake test files under `test/tool/`, `test/consistency/` and a `*_perf_test.dart`, run with `FIN_CHART_FLUTTER` pointing at a fake flutter that records its arguments: `--consistency` passes exactly the `test/consistency/` files, `--no-timing` passes none of them and no timing test, the plain run passes every file, so each consistency test runs exactly once in a full run (contract T1, SC-002)

### Implementation for User Story 3

- [X] T012 [US3] Add `--consistency` to `scripts/test.sh`: runs `test/consistency/*_test.dart` with log name `consistency` (`consistency-latest.log`, `.status`); `--no-timing` leaves `test/consistency/` out; the plain run still runs everything; `FIN_CHART_FLUTTER` (tests only) replaces the `flutter` command; usage comment updated (contract T1)
- [X] T013 [US3] Add the item `consistency|both|both|both|stream|consistency-latest.log|bash scripts/test.sh --consistency` after `test-timing` in `scripts/check_items.sh` (data-model.md `CheckItem.changes` = both)
- [X] T014 [US3] Add the `consistency` row to the README check table and describe `test/consistency/` in `README.md` (layout and the test commands)
- [X] T015 [US3] Branch protection (research D8): confirm with `gh pr list --state open` that no other pull request is open, ask the owner to approve, then run `scripts/github_protection.sh --apply` and `scripts/github_protection.sh --check` (must exit 0); this precedes the commit that contains T013
- [X] T016 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: the consistency item runs and is required; every run still runs every item

---

## Phase 4: User Story 1 - A documents-only commit runs only what documents can break (Priority: P1) 🎯 MVP

**Goal**: in a hook run, a documents-only commit runs `language` and `consistency` and carries every other item's recorded
success from the parent tree (FR-001, FR-003–FR-005; contract B1, D1–D4, H8)

**Independent Test**: in a throwaway repository with fake items, record a full run, commit a change to one `.md` file
through the hook path; only the items with `changes` documents or both run, the others get carried lines naming the
parent tree, and `scripts/report_checks.sh` reads the record like any other

### Tests for User Story 1

- [X] T017 [P] [US1] Script tests first in `scripts/test_check_report.sh` (new section "021 kinds of change", throwaway repositories from `new_project`, fake items of each `changes` value that record their runs, `FIN_CHART_RECORD_TREE` / `FIN_CHART_PARENT_TREE` set as the hook does): B1 one case per kind (documents, code, both, none), a rename `a.md` → `a.txt` counts as code, `README.MD` counts as code; D1 a documents-only commit runs only documents and both items; D2 `added-checks-time` runs again when `integration-script-tests` or `git-hook-tests` runs; D3 the carried line is `item, success, "skipped: documents only; passed on parent tree <P>", time` and a second documents-only commit on top names the first tree P, not its own parent; D3 the result table shows `skipped (documents only; passed on parent tree <12 chars>)`; D4 a failing item that runs still cancels (exit 1) and integration items after it are "not run"; the carried summaries stay ≤ 140 characters (data-model.md "Change kind", "Item decision", "Local result record")
- [X] T018 [P] [US1] Hook tests first in `scripts/test_git_hooks.sh`: the fake check script also records `FIN_CHART_PARENT_TREE`; a normal commit hands over `HEAD^{tree}` of the parent; a first commit hands over an empty value; a merge hands over the first parent's tree; an amend hands over the amended commit's tree; an item started by `check.sh` never sees the variable (contract H8)

### Implementation for User Story 1

- [X] T019 [US1] Hand over the parent tree in `dev_config/git/hooks/pre-commit`: `parent_tree="$(git rev-parse -q --verify 'HEAD^{tree}' || true)"` computed with git's hook environment, passed as `FIN_CHART_PARENT_TREE` next to `FIN_CHART_RECORD_TREE`; header comment names 021 contract H8
- [X] T020 [US1] Implement the kind and the item decision in `scripts/check.sh`: unset `FIN_CHART_PARENT_TREE` with `FIN_CHART_RECORD_TREE` before items run; when both are handed over (record tree a tree id) compute the kind with `git diff-tree -r --name-only --no-renames` (data-model.md "Change kind"); per item apply data-model.md "Item decision" steps 2–5; a carried item adds its record line (data-model.md "Local result record", origin from the parent line) and the table line, never runs, never counts as a failure; print one line `[check] change kind: <kind> (parent tree <12 chars>)`; header comment and usage describe the rule (research D1, D3, D6, D7)
- [X] T021 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass; check the `check-report-tests` time against its 20 s budget and, if over, stop and ask the owner (research D9)

**Checkpoint**: documents-only commits carry code items; the MVP works

---

## Phase 5: User Story 2 - Nothing is skipped that has not passed on the same content (Priority: P1)

**Goal**: every case where the hook cannot prove identical content runs every item (FR-002, FR-004, FR-010; contract B2,
B3, D5; research D2)

**Independent Test**: in throwaway repositories, a mixed commit, a parent without results or with a failed item, a first
commit, an untracked file, a wrong hand-over and a manual run each run every item

### Tests for User Story 2

- [X] T022 [US2] Script tests first in `scripts/test_check_report.sh` (section "021 kinds of change"): B2 no carry when the record tree is `none:<reason>`, when the parent tree is empty or not a tree, when an untracked file exists, when the working tree differs from the handed tree (a handed tree of other content), each printing the "not determined" line (FR-002, FR-010); D1 a parent line `failure` or a missing parent line runs the item; D5 `scripts/check.sh` and `scripts/check.sh --only <item>` without the hand-over run every selected item and print no kind line, and `scripts/report_checks.sh --run` runs every item (together with the existing W2 test, which keeps every GitHub job a `scripts/check.sh --only <item>` run without the hand-over, this covers US2 scenario 4 and FR-009); B3 the usage of `scripts/check.sh` names no option to skip or choose a kind, and no `FIN_CHART_*` variable other than the two trees changes which items run (grep of `scripts/check.sh` for the variables it reads)

### Implementation for User Story 2

- [X] T023 [US2] Add the content guard to `scripts/check.sh` (data-model.md "Change kind", last row; research D2): no kind unless the working tree has no untracked files and `git diff --quiet <record tree>` holds, and the parent tree resolves with `git cat-file -t` as `tree`; otherwise print `[check] change kind: not determined (<reason>); every item runs`
- [X] T024 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: every fallback runs every item; carrying needs identical content

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T025 [P] Update `specs/architecture.md` as listed in plan.md Design Delta: Design Principles "Automated verification only" (items run by kind of change, carried successes, GitHub in full), the development-check node `check` (kind of change, carried results, the `consistency` item over `test/consistency/`), the `preCommit → check` edge label (committed and parent trees), and a 2026-12 change log entry for 021
- [X] T026 [P] Update `README.md` "Checks: local and on GitHub": what a documents-only, code-only, mixed and manual run does, the carried `skipped:` line, that GitHub runs every item (FR-013)
- [X] T027 [P] Update `CLAUDE.md`: the commands table (`scripts/check.sh` runs by kind of change in the hook; `scripts/test.sh --consistency`), the logs list (`consistency-latest.log`), the Architecture tree (`test/consistency/` with the three tests, removed from `test/tool/`), "Git Branches" automatic checks (the hook hands over the parent tree; carried results)
- [X] T028 [P] Add 021 to the index in `specs/README.md`
- [X] T029 Record the expected effects of SC-001 and SC-002 (their pass conditions are tested by T004, T011, T017 and T022; the times are measurements, not pass conditions) from the recorded results: the item seconds of the branch's first documents-only commit (from `.dev/checks/<tree>.tsv` and the hook output) and of a code commit against the last full run on `develop`; record both in `specs/021-commit-checks-by-change/format-comparison.md`
- [X] T030 Dual design documents: update `specs/021-commit-checks-by-change/format-comparison.md` (Implementation Scope actual column, Effort, Verdict) and the Decision Log of `specs/021-commit-checks-by-change/legacy-design.md`
- [X] T031 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch, including the protection change and the SC measurements
- [X] T032 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass
- [X] T033 After the push: `scripts/verify_pr_checks.sh` reports the pull request's head complete with every required context, `local/consistency` and `ci/consistency` included, and the carried items reported as `success` (SC-004); the head's verdict in `.dev/checks/verified.tsv` is `pass` (every required context green on both sides, so every required `ci/<item>` agrees with its `local/<item>`, SC-005); record the verdict in the `docs/SESSION_LOG.md` note

### Added after T033's first run (owner decision 2026-12-06: fix inside 021)

The first verification of pull request #3 judged its head `fail` with `blocked correctly: no`: every required check was
green and GitHub said `CLEAN`, but `scripts/verify_pr_checks.sh` (020) read the merge state once, before waiting for the
checks, and judged the finished head against that stale `BLOCKED`. Contract V6.

- [X] T034 Script test first in `scripts/test_check_report.sh`, case 119: a verifier that waits for a pending head judges
  it with the merge state read after the wait (a fake judgement answering `BLOCKED` to the first pull-request question
  and `CLEAN` afterwards); it failed before T035
- [X] T035 `scripts/verify_pr_checks.sh`: `read_pr` reads the open pull request (number, base, head, merge state, draft)
  and runs again before every judgement
- [X] T036 Run `scripts/check.sh` (the commit's pre-commit run); on failure read `.dev/logs/*-latest.log` and fix
- [X] T037 After pushing T034-T036, run T033 again on the new head and record its verdict in `docs/SESSION_LOG.md`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none; T001 needs the owner's approval (given 2026-12-02 for the amendment; the wording is shown
  in `/speckit-constitution`)
- **Foundational (Phase 2)**: after Setup; blocks every story
- **US3 (Phase 3)**: after Foundational; must precede US1 (Order Note); T015 needs the owner's approval and precedes the
  commit containing T013
- **US1 (Phase 4)**: after US3
- **US2 (Phase 5)**: after US1 (same file `scripts/check.sh`, same test section)
- **Documentation and Handoff (Phase 6)**: after US2

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- One Edit or Write per `.dart` file per message (T009–T011)
- Story complete (checks pass) before moving to the next one

### Parallel Opportunities

- T003 and T004 (different files)
- T017 and T018 (different scripts)
- T025–T028 (different documents)

### Parallel Example: User Story 1

```text
T017 scripts/test_check_report.sh  "021 kinds of change" cases
T018 scripts/test_git_hooks.sh     hand-over of FIN_CHART_PARENT_TREE
```

---

## Implementation Strategy

### MVP First (User Story 1, with its prerequisite User Story 3)

1. Phase 1: constitution amendment
2. Phase 2: the `changes` field
3. Phase 3: the consistency item and the protection
4. Phase 4: carrying on documents-only commits
5. **STOP and VALIDATE**: a real documents-only commit on this branch carries the code items; report to the owner

### Incremental Delivery

1. Setup + Foundational → every item states its kinds
2. US3 → consistency item required → report
3. US1 → documents-only commits fast → report
4. US2 → every fallback proven by tests → report
5. Documentation and handoff → pull request

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- The assertion report will list `hasLength(6)` → `hasLength(7)` and the moved test files; both are expected (plan.md
  Constitution Check III)
