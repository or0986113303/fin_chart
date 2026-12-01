---

description: "Task list template for feature implementation (fin_chart override)"
---

# Tasks: [FEATURE NAME]

**Input**: Design documents from `/specs/[###-feature-name]/`

**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- `scripts/check.sh` includes the integration tests (emulator and headless Chrome), and the pre-commit
  hook runs it for every commit; its per-item results are reported to GitHub on push and are required
  for every pull request into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

<!--
  ============================================================================
  IMPORTANT: The tasks below are SAMPLE TASKS for illustration purposes only.

  The /speckit-tasks command MUST replace these with actual tasks based on:
  - User stories from spec.md (with their priorities P1, P2, P3...)
  - Feature requirements from plan.md
  - Entities from data-model.md
  - Contracts from contracts/

  Tasks MUST be organized by user story so each story can be:
  - Implemented independently
  - Tested independently
  - Delivered as an MVP increment

  DO NOT keep these sample tasks in the generated tasks.md file.
  The Phase Rules and the final phase's fixed tasks MUST be kept.
  ============================================================================
-->

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Dependencies and structure the feature needs

- [ ] T001 Add [package] to pubspec.yaml (reason recorded in research.md, Constitution IV)
- [ ] T002 Run `scripts/check.sh`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Models, pure functions and state that every user story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T003 [P] Unit tests for [function] in test/[area]/[name]_test.dart
- [ ] T004 [P] Create [Model] in lib/models/[name].dart
- [ ] T005 Implement [function] in lib/[area]/[name].dart
- [ ] T006 Run `scripts/check.sh`

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - [Title] (Priority: P1) 🎯 MVP

**Goal**: [Brief description of what this story delivers]

**Independent Test**: [How to verify this story works on its own]

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T007 [P] [US1] State test for [behavior] in test/state/app_state_test.dart
- [ ] T008 [P] [US1] Widget flow test for [user journey] in test/widget/app_flow_test.dart

### Implementation for User Story 1

- [ ] T009 [US1] Add [setting] to AppState and SettingsStore in lib/state/app_state.dart, lib/data/settings_store.dart
- [ ] T010 [US1] Implement [UI] in lib/screens/[screen].dart
- [ ] T011 [US1] Run `scripts/check.sh`

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

[Add more user story phases as needed, following the same pattern]

---

## Phase N: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] TXXX Update `specs/architecture.md` as listed in plan.md Design Delta (or note "no change")
- [ ] TXXX Dual design documents: update `format-comparison.md` with what the implementation actually changed
- [ ] TXXX Update `CLAUDE.md` if commands, conventions or the architecture summary changed
- [ ] TXXX Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] TXXX Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion; proceed in priority order (P1 → P2 → P3)
- **Documentation and Handoff (Final Phase)**: Depends on all desired user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Tasks marked [P] touch different files and can be done in any order within their phase
- Tests for a user story marked [P] can be written together

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 → Test independently → report
3. Add User Story 2 → Test independently → report
4. Each story adds value without breaking previous stories

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
