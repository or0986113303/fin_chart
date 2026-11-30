---

description: "Tasks for 019-fix-readme-emulator"
---

# Tasks: README Says WSL Cannot Use an Android Emulator (documentation fix)

**Input**: Design documents from `/specs/019-fix-readme-emulator/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/readme.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no wrapper.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow), one Edit or Write
  of `test/tool/readme_test.dart` per message

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- A phase that adds or changes a wrapper also ends with `scripts/integration_test.sh` (emulator and
  headless Chrome); the merge hook runs it again before every merge into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

No Setup phase: no package or structure is added (plan.md Technical Context).

---

## Phase 1: Foundational (Blocking Prerequisites)

**Purpose**: the readers every rule of the README test needs

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T001 Create `test/tool/readme_test.dart` with the readers of data-model.md, used by every later rule:
  README text and its sentences (data-model.md `README sentence`), launch configuration names
  (`Launch configuration name`, `jsonDecode` of `dev_config/vscode/launch.json`), task labels (`Task label`,
  `dev_config/vscode/tasks.json`), the script list and each script's usage text (`Script`), the script references
  of README with their following word (`Script reference`, research D3), and the market source names
  (`Market source name`, `MarketSource.values`); plus one `group('README')` with a smoke test that every reader
  returns a non-empty result (paths relative to the repository root, as in `test/tool/integration_manifest_test.dart`)
- [ ] T002 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: readers ready; the rules can be added story by story

---

## Phase 2: User Story 1 - A developer debugs on the Android emulator by following README (Priority: P1) 🎯 MVP

**Goal**: README section 3 states that the emulator works inside WSL and how to check, start and debug on it

**Independent Test**: rules R1, R2 and the Windows viewing-only part of R3 of `contracts/readme.md` pass; the old
sentence put back makes R1 fail

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T003 [US1] Add the tests of rules R1 (no sentence with "cannot use" followed by "emulator"), R2
  (`WSLg`, `scripts/emulator.sh --dry-run` / `--wait` / `--list` and "fin_chart: Android emulator (debug)" named)
  and the viewing-only part of R3 (a sentence naming `scripts/emulator.sh --windows` also names `adb`) of
  `contracts/readme.md` to
  `test/tool/readme_test.dart`; each failure message names the rule and the text; run
  `scripts/test.sh test/tool/readme_test.dart` and confirm R1 and R2 fail on the current README

### Implementation for User Story 1

- [ ] T004 [US1] Rewrite `README.md` section 3 as "Running on Android" with the subsection "Emulator (inside WSL)"
  of research D1: the Linux SDK emulator through WSLg, `scripts/emulator.sh --dry-run` (missing parts and fixes,
  installs nothing), `scripts/emulator.sh` / `--wait` / `--list`, F5 on "fin_chart: Android emulator (debug)" with
  its pre-launch task "Android: start the emulator and wait", and the note that the Windows emulator is for viewing
  only (`scripts/emulator.sh --windows`; WSL's `adb` cannot reach it); point to CLAUDE.md for the one-time setup
  details; keep the APK build line and leave the old phone steps below the new subsection until T007 replaces them
- [ ] T005 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix
  until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: the reported bug is fixed and guarded

---

## Phase 3: User Story 2 - A developer debugs on a real phone by following README (Priority: P2)

**Goal**: the phone path uses the project's script and launch configuration; every name README uses exists

**Independent Test**: rules R3 (phone part), R4, R5 and R6 pass; "fin_chart: Android" put back makes R4 fail

### Tests for User Story 2

- [ ] T006 [US2] Add the tests of rules R3 (`scripts/android_device.sh` and "fin_chart: Android device (debug; the
  phone selected in the status bar)" named), R4 (every quoted `fin_chart: ` text is a launch configuration name),
  R5 (every quoted text after `task` / `Task` is a task label) and R6 (every `scripts/<name>.sh` exists, a following
  word appears in its usage as `scripts/<name>.sh <word>`) to `test/tool/readme_test.dart`; run it and confirm R3,
  R4 and R5 fail on the current README (section 2 names "fin_chart: Android" and shortened task labels)

### Implementation for User Story 2

- [ ] T007 [US2] Add the subsection "Real phone" to `README.md` section 3 (research D1:
  `scripts/android_device.sh pair` / `connect` / `usb`, selecting the phone in the status bar, F5 on "fin_chart:
  Android device (debug; the phone selected in the status bar)" with its pre-launch check), and update the table of
  section 2: the Android rows name both launch configurations, every task is quoted by its full label
- [ ] T008 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix
  until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: every launch configuration, task, script and option in README exists

---

## Phase 4: User Story 3 - README describes the app and tools of today's develop (Priority: P3)

**Goal**: feature summary, limitations, layout and the Windows-drive note match `develop`

**Independent Test**: rules R7, R8 and R9 pass

### Tests for User Story 3

- [ ] T009 [US3] Add the tests of rules R7 (the feature list before section 1 names every `MarketSource.displayName`
  and every feature keyword of the rule; data-model.md `Feature list`, `Feature keyword`), R8 (no sentence with
  "not implemented" together with "live" or "stream") and R9 (the layout names every `scripts/*.sh` base name except
  `_env` and the `test_*` family, and the folders `lib/`, `test/`, `integration_test/`, `tool/`, `specs/`,
  `scripts/`, `dev_config/`) to `test/tool/readme_test.dart`; run it and confirm R7, R8 and R9 fail on the current
  README

### Implementation for User Story 3

- [ ] T010 [US3] Update `README.md`: the feature list at the top (research D5), the one sentence about working on the
  Windows drive in section 1 (research D4), the layout of section 4 (every script family, `integration_test/`,
  `tool/`), and the known limitations of section 5 (research D5)
- [ ] T011 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix
  until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: README matches `develop`

---

## Phase 5: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T012 Update `specs/architecture.md` as listed in plan.md Design Delta: no change to the app architecture (note
  it in the handoff); add the 019 entry to `specs/README.md`
- [ ] T013 Dual design documents: update `format-comparison.md` with what the implementation actually changed and the
  verdict; fill the Decision Log of `legacy-design.md`
- [ ] T014 Update `CLAUDE.md`: the `test/` → `tool/` line of "Architecture" mentions the README rules (019)
- [ ] T015 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] T016 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Foundational (Phase 1)**: no dependencies - BLOCKS all user stories
- **User Stories (Phases 2-4)**: depend on Phase 1; proceed in priority order (P1 → P2 → P3). They change the same two
  files (`test/tool/readme_test.dart`, `README.md`), so they run one after another
- **Documentation and Handoff (Phase 5)**: depends on all user stories

### Within Each User Story

- The rule tests are written and FAIL before README is changed
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- None inside the stories: every task of a story touches `test/tool/readme_test.dart` or `README.md` in turn
- In Phase 5, T012, T013 and T014 touch different files and can be done in any order

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Foundational
2. Complete Phase 2: User Story 1 (the reported sentence fixed and guarded)
3. **STOP and VALIDATE**: R1 / R2 pass, report to the user

### Incremental Delivery

1. Foundational → readers ready
2. US1 → emulator section → report
3. US2 → phone section and every name checked → report
4. US3 → the rest of README → report

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
