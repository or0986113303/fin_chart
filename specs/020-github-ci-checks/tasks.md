---

description: "Tasks for 020-github-ci-checks (fin_chart override of the tasks template)"
---

# Tasks: Separate GitHub and Local Test Flows with Checks GitHub Can Confirm

**Input**: Design documents from `/specs/020-github-ci-checks/`

**Prerequisites**: plan.md, spec.md, research.md (D1–D13), data-model.md, contracts/check-flows.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic starts with its test
tasks. This feature adds no Dart wrapper; scripts are tested with fake tools and throwaway repositories, the `gh`
calls with a fake `gh` (plan Complexity Tracking).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1–US4 of spec.md)
- Include exact file paths in descriptions

## Path Conventions

- Scripts in `scripts/`, hooks in `dev_config/git/hooks/` (used in place), workflow in `.github/workflows/`,
  Dart tests in `test/tool/`
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)
- Temporary files (the mirror for the rewrite, throwaway output) go to `.dev/` or the session scratchpad, never `/tmp`

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- A phase that adds or changes a wrapper also ends with `scripts/integration_test.sh` (emulator and
  headless Chrome). From T011 on, `scripts/check.sh` itself runs both integration platforms (FR-015).
- Three failed rounds on the same problem: stop and report to the user.
- Every action outside the repository (pushing, creating or renaming GitHub repositories, changing visibility,
  applying protection, installing a tool) is named in its task and done only after the owner confirms it.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: The constitution and the version pin the rest builds on

- [ ] T001 Amend the constitution 2.1.0 → 2.2.0 with `/speckit-constitution` (research D12): Principle II and
  Development Workflow say the integration tests run in the pre-commit hook for every commit, the local results are
  reported to GitHub per item, and `develop` / `main` accept changes only through pull requests whose required checks
  are green; Sync Impact Report updated; owner approval of the draft before it is written, in
  `.specify/memory/constitution.md`
- [ ] T002 Update the project templates to the amended rule: Phase Rules of
  `.specify/templates/overrides/tasks-template.md` (no "merge hook runs it before every merge") and gate II of
  `.specify/templates/overrides/plan-template.md`
- [ ] T003 [P] Create `dev_config/flutter-version` holding `3.50.0` (data-model.md "Flutter version pin", research D3)
- [ ] T004 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The single item list and `scripts/check.sh` driven by it (research D1); every story reads them

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T005 [P] Dart tests C1–C3 in `test/tool/check_items_test.dart`: run `bash scripts/check_items.sh --list` and
  `--ci-json`; the 14 items of data-model.md "Check item" in run order; `Check item.name` unique;
  `Check item.required` never names a side `Check item.where` lacks; every script named by `Check item.command` exists
- [ ] T006 [P] Create `scripts/test_check_report.sh` (throwaway repositories under its own temporary root, fake item
  commands through `FIN_CHART_CHECK_ITEMS`, fake `flutter`, `FIN_CHART_GH` for later tasks) with cases K1, K2, K4 of
  contracts/check-flows.md: full run prints one line per item and exits 0 only when all pass; the integration items
  show `not run` after an earlier failure while the other items still run; `--only <item>` runs one item, unknown
  item exits 2; `--fix` reaches the analyzer item
- [ ] T007 [P] Shell tests in `scripts/test_check_report.sh` for the `flutter-version` item: equal versions pass;
  a different `frameworkVersion` fails naming both (fake `flutter --version --machine`)
- [ ] T008 Create `scripts/check_items.sh` with the items, fields and order of data-model.md "Check item"
  (`Check item.name`, `.where`, `.required`, `.command`, `.log`), `--list`, `--ci-json`, and an override of the list for
  tests (`FIN_CHART_CHECK_ITEMS`)
- [ ] T009 Add `--no-timing` and `--timing-only` to `scripts/test.sh` for the `test` and `test-timing` items (without
  options it behaves as today); log names stay `test-latest.log` (and `test-timing-latest.log` for the second)
- [ ] T010 [P] Add `FIN_CHART_FLUTTER_HOME` to `scripts/_env.sh` (its `bin` first on `PATH` when set; research D3)
- [ ] T011 Rewrite `scripts/check.sh` to run the items of `scripts/check_items.sh` in order (K1, K2, K4): the
  `flutter-version` item (reads `dev_config/flutter-version`), `added-checks-time` measured over the script-test items
  as today plus `check-report-tests`, `integration-device` / `integration-web` as `scripts/integration_test.sh
  --device-only` / `--web-only` skipped after an earlier failure, `--only <item>`, `--list`; result table and the
  assertion and lock reports as today
- [ ] T012 Register `scripts/test_check_report.sh` as the `check-report-tests` item (log
  `.dev/logs/check-report-tests-latest.log`) and confirm T005–T007 now pass
- [ ] T013 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass (this is the first run that includes both
  integration platforms)

**Checkpoint**: one item list; `scripts/check.sh` runs every local item, integration included

---

## Phase 3: User Story 1 - GitHub runs the automated checks on every pushed change (Priority: P1) 🎯 MVP

**Goal**: one `ci/<item>` check per CI item on every push and pull request, plus `ci/integration-web` and
`ci/session-log`

**Independent Test**: push the branch with a deliberately failing unit test: only `ci/test` is red with the failing
test named; fixed and pushed again: green (spec US1)

### Tests for User Story 1

- [ ] T014 [P] [US1] Dart tests W1–W5 in `test/tool/check_items_test.dart`: triggers and concurrency, matrix from
  `scripts/check_items.sh --ci-json`, job names `ci/${{ matrix.item }}`, `ci/integration-web`, `ci/session-log` on pull
  requests into `develop`, `permissions: contents: read`, no `secrets.`, every `uses:` an `actions/*` action pinned to a
  40-character SHA, Flutter from `dev_config/flutter-version` (reads `.github/workflows/checks.yml` as text)
- [ ] T015 [P] [US1] Cases H6 in `scripts/test_git_hooks.sh`: `check_session_log.sh --base <rev> --head <rev>` exits 0
  when the branch changed `docs/SESSION_LOG.md` since the merge base, 1 naming the file otherwise
- [ ] T016 [P] [US1] Case in `scripts/test_integration_test.sh`: a web group failing with HTTP 403 or 451 is marked
  `regional refusal (HTTP <code>)` in the summary (research D7)

### Implementation for User Story 1

- [ ] T017 [US1] Add `--base` / `--head` to `dev_config/git/hooks/check_session_log.sh` (research D9)
- [ ] T018 [US1] Mark regional refusals in the summary of `scripts/integration_test.sh`; where a source group's
  failure message lacks the HTTP status, add it to the case's message in `integration_test/src/source_groups.dart`
  (research D7)
- [ ] T019 [US1] Create `.github/workflows/checks.yml` as research D2: `items` job (`--ci-json` output), matrix job
  `ci/<item>` (Flutter clone at `dev_config/flutter-version` cached with `actions/cache`, `FIN_CHART_FLUTTER_HOME`,
  `scripts/check.sh --only`, logs uploaded with `actions/upload-artifact`), `ci/integration-web` (runner Chrome and
  chromedriver, policy file written with `sudo`), `ci/session-log` (pull requests into `develop`); actions pinned by SHA
- [ ] T020 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass
- [ ] T021 [US1] With the owner's go-ahead, push `020-github-ci-checks` to the current (private) `origin` and open a
  draft pull request into `develop`; read every `ci/*` result; fix what fails only on a clean machine (FR-012: fixed or
  reported, never excluded); record each `ci/integration-web` group result in research.md "Trial"
- [ ] T022 [US1] SC-003 trial on a throwaway branch: one deliberately broken analyzer rule, unit test, language rule
  and script test, each turning exactly its own `ci/*` check red; record the run links in research.md "Trial"; delete
  the throwaway branch afterwards

**Checkpoint**: GitHub shows one check per item; MVP delivered

---

## Phase 4: User Story 2 - Local-only checks are reported to GitHub (Priority: P1)

**Goal**: every commit records its per-item results by tree; `git push` reports them as `local/<item>`

**Independent Test**: commit (hook runs everything), push: every `local/*` check is on the head within a minute; a
rebased commit shows them missing until `scripts/report_checks.sh --run HEAD` (spec US2)

### Tests for User Story 2

- [ ] T023 [P] [US2] Cases K3 in `scripts/test_check_report.sh`: a full run with worktree = index and no untracked file
  writes `.dev/checks/<tree>.tsv` with the fields of data-model.md "Local result record"
  (`Local result record.item`, `.state`, `.summary` ≤ 140 characters, `.time`); a dirty tree writes nothing and prints
  the reason; only the 200 newest records are kept
- [ ] T024 [P] [US2] Cases R1–R5 in `scripts/test_check_report.sh` with a fake `gh` that logs its calls: one status per
  record line with the fields of data-model.md "Local check report" (`context`, `state`, `description`, no
  `target_url`); a commit without a record posts nothing and is listed; `--after-push` waits until the commit is
  visible and gives up after `FIN_CHART_REPORT_WAIT`; `--run` refuses a dirty tree; a failing `gh` leaves the unsent
  pairs in `report-latest.status`
- [ ] T025 [P] [US2] Rewrite the hook cases of `scripts/test_git_hooks.sh` for H1–H5: every commit (merges included)
  runs the full item list and is cancelled when it fails; no merge-only integration step and no session-log check in
  `pre-commit`; `pre-push` returns 0 at once with `gh` missing and prints a previous failed report; no hook moves
  `develop`. Removed merge cases appear in the assertion report for the owner (Constitution III review)

### Implementation for User Story 2

- [ ] T026 [US2] Record results in `scripts/check.sh` after a full run with a clean tree (K3; data-model.md
  "Local result record")
- [ ] T027 [US2] Create `scripts/report_checks.sh` (R1–R5; research D4; data-model.md "Local check report"):
  `<rev>...`, `--after-push`, `--run`, repository from `origin`, `FIN_CHART_GH`, `.dev/logs/report-latest.{log,status}`
- [ ] T028 [US2] Simplify `dev_config/git/hooks/pre-commit` to run `scripts/check.sh` for every commit (H1, H2; research
  D10) and create `dev_config/git/hooks/pre-push` (H3, H4)
- [ ] T029 [US2] Remove `dev_config/git/hooks/post-merge`, `post-commit` and `sync_develop.sh` (H5; research D8)
- [ ] T030 [US2] Show an unsent or failed report in the SessionStart summary (`dev_config/claude/hooks/`, the script that
  prints the latest checks) with the resend command, then run `scripts/install_dev_config.sh -y`
- [ ] T031 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass
- [ ] T032 [US2] Commit (hook records), push to `origin`: confirm every `local/*` check appears on the head within a
  minute (SC-006) and the summaries read correctly; record in research.md "Trial"

**Checkpoint**: the pull request shows every `local/*` and `ci/*` check

---

## Phase 5: User Story 3 - GitHub refuses a pull request without a fully passing local report (Priority: P1)

**Goal**: the rewritten history published as a new public repository; `develop` and `main` protected

**Independent Test**: a pull request missing one `local/*` check cannot be merged; a direct push to `develop` is refused;
a mirror of the public repository has no personal address (spec US3)

### Tests for User Story 3

- [ ] T033 [P] [US3] Cases A1–A3 in `scripts/test_check_report.sh`: a planted repository (private key header, a token,
  `password=` with a value, `key.properties`, a non-noreply author) gives each finding with only 4 characters of a
  value and exit 1; a clean repository with only noreply addresses exits 0; `--repo` on a bare repository with a
  `refs/pull/1/head` ref scans that ref too
- [ ] T034 [P] [US3] Cases P1–P2 in `scripts/test_check_report.sh` with a fake `gh`: `--show` builds the protection of
  data-model.md "Required check set" for `develop` (with `ci/session-log`, `strict: true`) and `main` (without,
  `strict: false`), `enforce_admins: true`, pull requests with 0 approvals, no force pushes or deletions, and prints the
  difference; `--apply` sends both PUTs
- [ ] T035 [P] [US3] Dart test in `test/tool/check_items_test.dart`: the required contexts of
  `scripts/github_protection.sh --show` (fake `gh`) equal the required items of `scripts/check_items.sh --list`
  (FR-009)

### Implementation for User Story 3

- [ ] T036 [US3] Create `scripts/publish_audit.sh` (A1–A3; research D11)
- [ ] T037 [US3] Create `scripts/github_protection.sh` (P1–P2; research D5)
- [ ] T038 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass
- [ ] T039 [US3] With the owner's approval, install `git-filter-repo` (`uv tool install git-filter-repo`; research
  D13); push every local branch not on `origin` (research D13 step 1)
- [ ] T040 [US3] Rewrite a mirror clone in `.dev/publish/` to the owner's noreply address and drop `refs/pull/*`
  (research D13 steps 2–4); run `scripts/publish_audit.sh --repo .dev/publish/fin_chart.git` and show the owner the
  output (step 5); stop on any finding
- [ ] T041 [US3] After the owner confirms: rename the old repository to `fin_chart-archive` (private), create the new
  public `fin_chart` with default branch `develop`, push `develop`, `main` and `020-github-ci-checks` (research D13
  step 6); run `scripts/publish_audit.sh --repo <public URL>`: 0 findings (step 7, SC-007)
- [ ] T042 [US3] Switch the local repository: `origin` → the new URL, each local branch reset to its rewritten
  counterpart, `user.email` = noreply; ask the owner to turn on "Block command line pushes that expose my email"
  (research D13 step 8)
- [ ] T043 [US3] Create `docs/history-rewrite.md`: reason and date, the audit output of T041, the table old SHA → new
  SHA for every SHA cited in `docs/` and `specs/` (from `filter-repo/commit-map`; research D13 step 9)
- [ ] T044 [US3] Run `scripts/github_protection.sh`, show the owner the planned protection, then `--apply` after the
  owner confirms; reopen the 020 pull request in the new repository
- [ ] T045 [US3] SC-005 trials, recorded in research.md "Trial": a direct push to `develop` is refused; the 020 pull
  request is blocked while a `local/*` check is missing (a commit made with a dirty working tree, so nothing was
  recorded) and while a `ci/*` check runs; allowed once `scripts/report_checks.sh --run HEAD` reported and all
  required checks are green
- [ ] T046 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: public repository with protected `develop` and `main`; the 020 pull request is gated by its checks

---

## Phase 6: User Story 4 - The two flows are documented (Priority: P3)

**Goal**: README and CLAUDE.md say which check runs where, kept true by a test

**Independent Test**: remove a row from README's check table: `check_items_test.dart` fails (spec US4)

### Tests for User Story 4

- [ ] T047 [P] [US4] Dart test D1 in `test/tool/check_items_test.dart`: README's check table has one row per item of
  `scripts/check_items.sh --list` plus `session-log`, with where it runs, whether it is required and its log
- [ ] T048 [P] [US4] Extend `test/tool/readme_test.dart` (D2): the layout names `scripts/check_items.sh`,
  `report_checks.sh`, `github_protection.sh`, `publish_audit.sh`, `test_check_report.sh`, `.github/workflows/` and
  `dev_config/flutter-version`

### Implementation for User Story 4

- [ ] T049 [US4] README: a section "Checks: local and on GitHub" with the check table, the commit → push → pull request
  → merge flow, the resend command, and the layout entries of T048 in `README.md`
- [ ] T050 [US4] CLAUDE.md: "Common Commands" (new scripts, `check.sh --only / --list`), "Development Workflow" and
  "Git Branches" rewritten for per-commit checks, reports, pull requests merged on GitHub and no `develop` sync, the
  architecture lines of the new scripts and `.github/`, and the new logs in `CLAUDE.md`
- [ ] T051 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T052 Update `specs/architecture.md` as listed in plan.md Design Delta: principle row "Automated verification
  only", the tooling component diagram, a Decision Log entry for 020
- [ ] T053 [P] Add a note to `specs/014-integration-tests/contracts/integration-run.md` "Merge hook" pointing to 020
  (per-commit runs), and add 020 to the index in `specs/README.md`
- [ ] T054 With the trial results of research.md, ask the owner whether `ci/integration-web` becomes required; apply the
  answer in `scripts/check_items.sh` (and `scripts/github_protection.sh --apply` if it changes)
- [ ] T055 Dual design documents: update `format-comparison.md` with what the implementation actually changed and the
  Verdict; record divergences in the Decision Log of `legacy-design.md`
- [ ] T056 Update `CLAUDE.md` if commands, conventions or the architecture summary changed since T050
- [ ] T057 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] T058 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass; push, and merge the 020 pull request on
  GitHub when the owner asks and every required check is green

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: T001 (constitution) before T028 (hook change) at the latest; T002 follows T001
- **Foundational (Phase 2)**: blocks all stories (item list, `check.sh`)
- **US1 (Phase 3)**: after Phase 2; T021–T022 need a push to the current `origin` (owner go-ahead)
- **US2 (Phase 4)**: after Phase 2; T032 needs the pull request of T021
- **US3 (Phase 5)**: after US1 and US2 (protection requires the `ci/*` and `local/*` checks to exist, or every pull
  request would be blocked forever); T039–T045 strictly in order, each external step after the owner confirms
- **US4 (Phase 6)**: after US1–US3 (documents describe the final flow)
- **Documentation and Handoff (Phase 7)**: last

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Scripts before hooks, hooks before pushes, pushes before trials
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Phase 2: T005, T006, T007 (different files); T010 next to T008/T009
- US1: T014, T015, T016
- US2: T023/T024 (same file: write in one sitting) and T025
- US3: T033/T034 (same file) and T035
- US4: T047, T048

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1 and Phase 2
2. Phase 3: GitHub checks on the private repository
3. **STOP and VALIDATE**: one check per item, failures attributed to the right check; report to the owner

### Incremental Delivery

1. US1 → checks visible on GitHub
2. US2 → local results visible on GitHub
3. US3 → public repository, protection enforces both
4. US4 → documents and their test

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each commit from T013 on takes the full check plus both integration platforms (owner-accepted, research D10)
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Never send the owner's personal e-mail address to any service; the mailmap file of T040 stays in `.dev/publish/`
