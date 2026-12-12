---

description: "Task list for 031 bug fix: the dev setup re-adds forced merge commits on develop and main"
---

# Tasks: Bug fix: the dev setup re-adds forced merge commits on develop and main

**Input**: Design documents from `/specs/031-fix-no-ff-merge-option/`

**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. This fix adds no app code and no wrapper; the install script is tested by running the real
script and real git in throwaway repositories (`scripts/test_git_hooks.sh`, item `git-hook-tests`).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2)
- Include exact file paths in descriptions

## Path Conventions

- Development tooling only: `scripts/` and documents; no `lib/` or `test/` change
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow); none are planned

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- `scripts/check.sh` includes the integration tests (emulator and headless Chrome), and the pre-commit
  hook runs it for every commit; its per-item results are reported to GitHub on push and are required
  for every pull request into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: the throwaway-repository helper every case uses (research D4)

- [X] T001 Add a helper to `scripts/test_git_hooks.sh` that builds a throwaway repository with a bare remote: copies the
  real `scripts/install_dev_config.sh` and `dev_config/git/hooks/` into it, creates empty `dev_config/claude/` and
  `dev_config/vscode/`, commits on `develop` and pushes `develop` and `main`, and points the hooks' full check at the
  existing fake (`FIN_CHART_CHECK_SCRIPT`, calls in `FAKE_HOOK_CALLS`); plus a helper that runs the copied install
  script with `-y` and standard input closed. Without `rsync` the cases fail with a FAIL line naming the missing tool,
  never pass or skip silently (analysis L1)
- [X] T002 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: none beyond Phase 1: the helper of T001 is the only shared part.

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Pulling a merged branch never builds a local merge commit (Priority: P1) 🎯 MVP

**Goal**: the setup never forces merge commits on `develop` / `main`, removes the old setting and makes pulls
fast-forward only (FR-001-FR-004, SC-001, SC-002)

**Independent Test**: in a throwaway repository with a remote, run the setup over the old setting, advance the remote
`develop`, pull: the local branch equals the remote one, no merge commit, no hook run; a pull that would need a merge is
refused

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T003 [US1] Cases in `scripts/test_git_hooks.sh` for the settings (contracts/install-git-settings.md G1-G6;
  data-model.md "Repository git settings" `core.hooksPath`, `pull.ff`, `branch.develop.mergeOptions`,
  `branch.main.mergeOptions`, "any other key"): after a fresh run `core.hooksPath` is `dev_config/git/hooks`, `pull.ff`
  is `only` in the repository configuration and neither `mergeOptions` exists; a repository with `--no-ff` on both
  branches (also a key written twice) is clean after one run; `branch.feature.mergeOptions` stays; a second run succeeds
  with the same settings; the printed summary mentions fast-forward-only pulls and no longer prints `--no-ff`; the
  script's header comment (the lines before `set -euo pipefail`) no longer describes `--no-ff` and names
  fast-forward-only pulls (FR-004, analysis D1); run outside a git repository the script succeeds and prints the
  existing "Not a git repository yet" note (spec Edge Cases, analysis E1)
- [X] T004 [US1] Cases in `scripts/test_git_hooks.sh` for the behaviour (G7, G8): after a commit pushed to the remote
  `develop` from a second clone, `git pull` on the local `develop` moves it to the remote commit with no new commit and
  `FAKE_HOOK_CALLS` unchanged; with a local commit the remote lacks, `git pull` fails, `HEAD` is unchanged and no hook
  ran; run T003-T004 and confirm they fail against the current script

### Implementation for User Story 1

- [X] T005 [US1] Change the git block of `scripts/install_dev_config.sh`: keep `core.hooksPath` (data-model.md
  "Repository git settings" `core.hooksPath`, unchanged, analysis C1); for `develop` and `main`
  remove every `mergeOptions` value when `git config --get-all` finds one (research D2; data-model.md "Repository git
  settings" `branch.develop.mergeOptions`, `branch.main.mergeOptions`); set `git config pull.ff only` (research D3;
  data-model.md `pull.ff`); update the header comment and the two printed summary lines (G5); T003-T004 pass
- [X] T006 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Hooks still check every commit and branch update (Priority: P2)

**Goal**: no check is weakened: commits and explicit merges on work branches still run their hooks (FR-005, SC-003)

**Independent Test**: after the setup ran, `git merge develop` on a work branch with its own commits makes a merge
commit and runs the merge hook once; a commit runs the commit hook

### Tests for User Story 2

- [X] T007 [US2] Cases in `scripts/test_git_hooks.sh` (G9): in the repository of T001 after the fixed setup ran,
  `git merge develop` on a work branch with its own commits creates a merge commit and the fake full check is called
  once; a commit on the work branch calls it once too

### Implementation for User Story 2

- [X] T008 [US2] Make T007 pass without weakening any hook (expected: no change, since the hooks and `core.hooksPath`
  stay); list in this task what changed
  - Changed: nothing. T007's cases (53-55) passed on their first run after T005. Checked against a mutation of the
    install script on a scratch copy (no `core.hooksPath`): 53 and 55 failed (no hook ran); 54 still passed, as a merge
    commit is made with or without hooks.
- [X] T009 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: All user stories are independently functional

---

## Phase 5: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T010 Cases in `scripts/test_git_hooks.sh` for the documents (FR-007, analysis D1), run against the real
  repository files read only: `CLAUDE.md` contains `git pull --ff-only`; neither `CLAUDE.md` nor
  `scripts/install_dev_config.sh` has a line containing both `mergeOptions` and `--no-ff` (the form of the old
  `git config "branch.$branch.mergeOptions" --no-ff` and of its summary line, analysis A1); run them and
  confirm they fail before T011
- [X] T011 Update `CLAUDE.md` "Git Branches" ("then `git pull --ff-only` on `develop` locally", research D5) and the
  description of the install script if it mentions merges (FR-007); T010 passes
- [X] T012 [P] Add the 031 entry to the Decision Log of `specs/architecture.md`
- [X] T013 Dual design documents: update `specs/031-fix-no-ff-merge-option/format-comparison.md` with what the
  implementation actually changed and which format predicted it better; mark `spec.md` and `legacy-design.md`
  Implemented; `specs/README.md` status Implemented
- [X] T014 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch, including that the owner reruns
  `scripts/install_dev_config.sh -y` once after the merge to clean the current `.git/config`
- [X] T015 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies
- **Foundational (Phase 2)**: empty
- **User Stories (Phase 3+)**: depend on T001; US1 before US2 (US2's cases run after the fixed setup)
- **Documentation and Handoff (Final Phase)**: Depends on both user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- T003, T004, T007 and T010 are cases of one test file: written in order, not in parallel
- T011 and T012 touch different files (T011 after its test T010)

### Parallel Example: Documentation

```text
Together: T011 (CLAUDE.md, after T010), T012 (specs/architecture.md)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 3: User Story 1 (the defect itself)
3. **STOP and VALIDATE**: report to the user

### Incremental Delivery

1. Setup → helper ready
2. User Story 1 → test independently → report
3. User Story 2 → test independently → report
4. Documents → merge; then the owner reruns `scripts/install_dev_config.sh -y` once

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Never change the owner's global git configuration; every case works in a throwaway repository
