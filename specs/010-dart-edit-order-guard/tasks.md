---

description: "Task list for 010-dart-edit-order-guard"
---

# Tasks: Dart Edit Order Guard and Port Forwarding Cleanup

**Input**: Design documents from `/specs/010-dart-edit-order-guard/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/edit-guard.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. A change that cannot be tested automatically gets a task stating how
it is verified instead.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure); this feature
  changes only `tool/`, `test/tool/`, `dev_config/` and documents
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- **Skeleton first** (007): a phase that adds a program starts with a skeleton that creates the functions its tests
  use, behaviour `throw UnimplementedError()`, so the project stays analyzable before any test is written.
- **One Edit or Write per Dart file per message** (owner, 2026-11-25; what this feature enforces): an import or
  definition goes in its own edit before the edit that uses it; a small file with distant changes is rewritten with one
  Write. Until the new hook is active (a new session after T010), this is kept by hand.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.

Abbreviations: **DM** = [data-model.md](data-model.md), **C** = [contracts/edit-guard.md](contracts/edit-guard.md),
**R** = [research.md](research.md) (D*n* = Decision *n*).

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: the starting point; no package is added (plan Technical Context).

- [X] T001 Run `scripts/check.sh` on the branch before any change and record the test count (baseline 674) in this
  task's line when done. Done 2026-11-25: all checks pass, 674 tests.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: the program `tool/edit_guard.dart` and its transcript reader, used by US1 (and its command line by US2).

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T002 Skeleton per Phase Rules in tool/edit_guard.dart: `main()` dispatching `--hook pre-edit` and
  `--analyzer-verdict <file>` (C "`tool/edit_guard.dart` modes"; unknown arguments print usage and exit 64); a
  `ToolCall` class with DM `ToolCall.messageId`, `ToolCall.toolUseId`, `ToolCall.name`, `ToolCall.input`,
  `ToolCall.lineIndex` (fields and constructor real); `readToolCalls(String path)`, `normalisePath(String path,
  String base)`, `preEditDecision(Map hookInput)` and `analyzerVerdict(String output)` throwing.
- [X] T003 Unit tests in test/tool/edit_guard_test.dart (group `transcript`): `readToolCalls` on synthetic transcript
  lines in the shape of R D1 (one line per `tool_use`, shared `message.id`, then `tool_result` lines): every call with
  its message id, tool use id, name, input and order; text, thinking and user lines ignored; an incomplete last line
  and unreadable lines skipped; a transcript larger than the first 64 KB tail still yields the calls of the last
  message (R D2); a missing file gives an empty list. Group `paths`: `normalisePath` resolves relative paths against the
  base, removes `.` and `..` and repeated separators (R D3).
- [X] T004 Implement `readToolCalls` (tail reading in growing chunks, R D2) and `normalisePath` (R D3) in
  tool/edit_guard.dart per DM "ToolCall".
- [X] T005 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Changes to one Dart file arrive one at a time (Priority: P1) 🎯 MVP

**Goal**: a second Edit / Write of the same Dart file in one assistant message is refused with the rule (FR-001–FR-003).

**Independent Test**: a fake hook input whose transcript holds an earlier Edit of the same file in the same message is
refused; alone, or for another file, it passes.

### Tests for User Story 1

- [X] T006 [US1] Unit tests in test/tool/edit_guard_test.dart (group `pre-edit`) for `preEditDecision` per DM "ToolCall"
  rule and C "Pre-edit check": refused when an earlier call of the same `ToolCall.messageId` is an Edit or Write of the
  same normalised `.dart` path (Edit after Edit, Write after Edit, Edit after Write, third of three, relative vs
  absolute spelling); the first call of a batch passes; another Dart file passes; a non-Dart file passes; the same file
  in an earlier message passes; the current call found by `tool_use_id` and, without it, by equal `tool_name` and
  `tool_input` (R D1); the second call is refused also when the first one failed (only the earlier `tool_use` counts,
  spec edge case); calls on sidechain lines (`isSidechain: true`, sub-agents) pass (spec edge case, as in 006); not found, missing transcript, unreadable input or missing fields pass; the deny JSON names the
  file and states the rule (C).
- [X] T007 [US1] End-to-end tests in test/tool/edit_guard_test.dart (group `pre-edit wrapper`): run
  `bash dev_config/claude/hooks/pre_edit_guard.sh` with hook JSON on stdin and a temporary transcript (created and
  deleted by the test): deny JSON on stdout for a second edit, nothing for a first, exit code 0 in every case, nothing
  and exit 0 for invalid JSON (as the 006 wrapper tests do).

### Implementation for User Story 1

- [X] T008 [US1] Implement `preEditDecision` and the `--hook pre-edit` mode in tool/edit_guard.dart per C "Pre-edit
  check" (stdin JSON, stdout deny JSON or nothing, always exit 0).
- [X] T009 [US1] Create dev_config/claude/hooks/pre_edit_guard.sh per C "Hook configuration" (project lookup like
  `pre_tool_language.sh`, `scripts/_env.sh`, exit 0 without `dart`, forward stdout, always exit 0).
- [X] T010 [US1] Add the `PreToolUse` `Edit|Write` entry to dev_config/claude/settings.json per C; run
  `scripts/install_dev_config.sh -y`.
- [X] T011 [US1] Measure `dart tool/edit_guard.dart --hook pre-edit` on this session's transcript (quickstart step 6);
  record the time in this task's line (SC-003: under 0.5 s). The post-edit path is measured in T016. Done 2026-11-25: 6.9 MB transcript, `dart tool/edit_guard.dart` 0.23 s with and without `tool_use_id`, through the
  wrapper 0.26 s.
- [X] T012 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: User Story 1 works on its own (live in the next session)

---

## Phase 4: User Story 2 - Expected "not used yet" warnings do not stop the assistant (Priority: P2)

**Goal**: the post-edit analysis passes with additional context when only the five "unused" warnings are reported
(FR-004, FR-005).

**Independent Test**: analyzer output with only `unused_import` gives the information verdict; with an error, blocking.

### Tests for User Story 2

- [X] T013 [US2] Unit tests in test/tool/edit_guard_test.dart (group `analyzer verdict`) for `analyzerVerdict` per DM
  "AnalyzerIssue" (`AnalyzerIssue.severity`, `AnalyzerIssue.code`) and R D4: no issues → clean; only warnings with the
  five codes (each code alone and mixed) → information with the additional-context JSON of C listing them; an error, an
  `info` lint or any other warning code alongside → blocking; an issue-like line that cannot be parsed → blocking; the
  real output shape of `dart analyze` (header line, `N issues found.`).
- [X] T014 [US2] End-to-end tests in test/tool/edit_guard_test.dart (group `post-edit wrapper`): run
  `bash dev_config/claude/hooks/post_edit_analyze.sh` with PostToolUse JSON naming a temporary Dart file (created and
  deleted by the test): a file with only an unused import → exit 0 and the additional-context JSON on stdout; a file
  with an undefined name → exit 2 with the issues on stderr; a clean file → exit 0 without output; a non-Dart file →
  exit 0.

### Implementation for User Story 2

- [X] T015 [US2] Implement `analyzerVerdict` and the `--analyzer-verdict <file>` mode in tool/edit_guard.dart per C
  (exit 0 / 10 / 2), parsing each issue into DM `AnalyzerIssue.severity`, `AnalyzerIssue.location`,
  `AnalyzerIssue.message` and `AnalyzerIssue.code`, with the verdict rule of DM "AnalyzerIssue".
- [X] T016 [US2] Change dev_config/claude/hooks/post_edit_analyze.sh per C "Post-edit analysis" (verdict only when the
  analyzer reported issues; a failing verdict program blocks as today); run `scripts/install_dev_config.sh -y`. Measure
  the hook on a clean file and on a file with an unused import, before and after the change; record both in this task's
  line (SC-003: unchanged when clean, at most 0.5 s more with issues). Done 2026-11-25: clean file 0.17 s before and after; a file with
  only an unused import 0.18 s (blocked) before, 0.39 s (information) after.
- [X] T017 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - The written rule matches what is enforced (Priority: P3)

**Goal**: `CLAUDE.md` states the enforced rule (FR-006).

**Independent Test**: reading Development Workflow item 6 and the hooks paragraph; no contradiction with US1 / US2.

- [X] T018 [US3] Rewrite Development Workflow item 6 of CLAUDE.md per C "`CLAUDE.md`" (one Edit or Write per Dart file per
  message, import or definition first, Write for small files with distant changes, the five warnings as information,
  the reason 008 / 009); add `pre_edit_guard.sh` to the hooks paragraph and `dart tool/edit_guard.dart` to Common
  Commands. Verified by reading (no automated test); the language check covers the file.
- [X] T019 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

---

## Phase 6: User Story 4 - Debug sessions do not pile up forwarded ports (Priority: P3)

**Goal**: a window reload clears forwarded ports (FR-007).

**Independent Test**: quickstart step 5.

- [X] T020 [US4] Add `"remote.restoreForwardedPorts": false` to dev_config/vscode/settings.json per R D7; run
  `scripts/install_dev_config.sh -y`. Verified by hand in T022 (no automated test can reach VS Code).
- [X] T021 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T022 Manual validation per quickstart.md steps 1–5 in a new Claude Code session and VS Code window (run by the
  owner where it needs the editor); record the results, including whether `tool_use_id` was present (R D1) and whether
  the workspace setting was honoured (R D7), in format-comparison.md.
- [X] T023 Update `specs/architecture.md` as listed in plan.md Design Delta (development checks subgraph: `pre_edit_guard.sh`,
  `tool/edit_guard.dart`, the changed post-edit path; Decision Log); add the 010 row to specs/README.md.
- [X] T024 Dual design documents: update `format-comparison.md` with what the implementation actually changed (the
  "Actually changed" column, effort, `/speckit-analyze` findings, Verdict) and the Decision Log of legacy-design.md.
- [X] T025 Update `CLAUDE.md` if commands, conventions or the architecture summary changed (tree: `tool/edit_guard.dart`,
  `test/tool/` description).
- [X] T026 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch; Next names SC-001: the next
  feature's handoff note states whether any analyzer error right after an edit came from the order of edits in one
  message.
- [X] T027 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no dependencies.
- **Foundational (Phase 2)**: after Setup; blocks US1 (the reader) and US2 (the command line).
- **US1 (Phase 3)**: after Foundational.
- **US2 (Phase 4)**: after Foundational; independent of US1 (different function and wrapper), done after it in practice
  because both edit tool/edit_guard.dart and test/tool/edit_guard_test.dart.
- **US3 (Phase 5)**: after US1 and US2 (describes them).
- **US4 (Phase 6)**: independent of everything else.
- **Documentation (Phase 7)**: after all stories; T022 needs a new session (hooks load at start).

### Within Each User Story

- Skeleton → tests (run, confirm they fail) → implementation → `scripts/check.sh`.

### Parallel Opportunities

- The tests of every phase share test/tool/edit_guard_test.dart and the program tool/edit_guard.dart, so their tasks
  run one after another (one Edit per Dart file per message); none is marked [P].
- US4 (T020) touches only dev_config/vscode/settings.json and can be done at any time.

## Parallel Example: Phase 4

```text
T020 dev_config/vscode/settings.json (US4) alongside any task of Phase 4
```

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

### Incremental Delivery

1. Setup + Foundational → reader ready
2. User Story 1 → the pre-edit refusal (MVP) → report
3. User Story 2 → information-only warnings → report
4. User Stories 3 and 4 → the rule in CLAUDE.md, the VS Code setting
5. Documentation and handoff, manual validation in a new session

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Commit only when the owner asks; never `--no-verify`.
