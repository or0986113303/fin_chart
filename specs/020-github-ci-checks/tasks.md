---

description: "Tasks for 020-github-ci-checks (fin_chart override of the tasks template)"
---

# Tasks: Separate GitHub and Local Test Flows with Checks GitHub Can Confirm

**Input**: Design documents from `/specs/020-github-ci-checks/`

**Prerequisites**: plan.md, spec.md, research.md (D1–D14), data-model.md, contracts/check-flows.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic starts with its test
tasks. This feature adds no Dart wrapper; scripts are tested with fake tools and throwaway repositories, the `gh`
calls with a fake `gh`, and the GitHub side is verified automatically by `local/github-settings` and
`scripts/verify_pr_checks.sh` (research D14). Trials on GitHub only supplement them.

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
- No test case is removed or loosened and no budget is raised without the owner's approval given before the change
  (Constitution III); a budget exceeded during the work stops it and is reported.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: The constitution and the version pin the rest builds on

- [X] T001 Amend the constitution 2.1.0 → 2.2.0 with `/speckit-constitution` (research D12): Principle II and
  Development Workflow say the integration tests run in the pre-commit hook for every commit, the local results are
  reported to GitHub per item, and `develop` / `main` accept changes only through pull requests whose required checks
  are green; Principle II gains the sentence on development tooling (fake-tool script tests plus automated
  verification of the real service); Sync Impact Report updated; owner approval of the draft before it is written, in
  `.specify/memory/constitution.md`
- [X] T002 Update the project templates to the amended rule: Phase Rules of
  `.specify/templates/overrides/tasks-template.md` (no "merge hook runs it before every merge") and gate II of
  `.specify/templates/overrides/plan-template.md`
- [X] T003 [P] Create `dev_config/flutter-version` holding `3.50.0` (data-model.md "Flutter version pin", research D3)
- [X] T004 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The single item list and `scripts/check.sh` driven by it (research D1); every story reads them

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T005 [P] Dart tests C1–C3 in `test/tool/check_items_test.dart`: run `bash scripts/check_items.sh --list` and
  `--ci-json`; the items of data-model.md "Check item" in run order, `session-log` listed but absent from `--ci-json`;
  `Check item.name` unique; `Check item.required` never names a side `Check item.where` lacks; every script named by
  `Check item.command` exists
- [X] T006 [P] Create `scripts/test_check_report.sh` (throwaway repositories under its own temporary root, fake item
  commands through `FIN_CHART_CHECK_ITEMS`, fake `flutter`, `FIN_CHART_GH` for later tasks, a git identity set inside
  each throwaway repository) with cases K1, K2, K4, K5 of contracts/check-flows.md: full run prints one line per item
  and exits 0 only when all pass; the integration items show `not run` after an earlier failure while the other items
  still run; `--only <item>` runs one item, unknown item exits 2; `--fix` reaches the analyzer item;
  `added-checks-time` sums only the integration-script and git-hook tests; `check-report-tests` fails over its own
  budget; an item exiting 3 for "GitHub unreachable" (the later `github-settings`) shows `not verified`, does not fail
  the run and gets no record line (P4)
- [X] T007 [P] Shell tests in `scripts/test_check_report.sh` for the `flutter-version` item: equal versions pass;
  a different `frameworkVersion` fails naming both (fake `flutter --version --machine`)
- [X] T008 Create `scripts/check_items.sh` with the items, fields and order of data-model.md "Check item"
  (`Check item.name`, `Check item.where` including `ci-pr-develop` for `session-log`, `Check item.required`,
  `Check item.command`, `Check item.log`), `--list`, `--ci-json`, and an override of the list for tests
  (`FIN_CHART_CHECK_ITEMS`)
- [X] T009 Add `--no-timing` and `--timing-only` to `scripts/test.sh` for the `test` and `test-timing` items (without
  options it behaves as today); logs `test-latest.log` and `test-timing-latest.log`
- [X] T010 [P] Add `FIN_CHART_FLUTTER_HOME` to `scripts/_env.sh` (its `bin` first on `PATH` when set; research D3);
  removed again after the first GitHub run, the workflow uses `$GITHUB_PATH` instead (research D3, Trial)
- [X] T011 Rewrite `scripts/check.sh` to run the local items of `scripts/check_items.sh` in order (K1, K2, K4, K5):
  the `flutter-version` item (reads `dev_config/flutter-version`), `added-checks-time` over `integration-script-tests`
  and `git-hook-tests` only (budget unchanged), `integration-device` / `integration-web` as
  `scripts/integration_test.sh --device-only` / `--web-only` skipped after an earlier failure, `--only <item>`,
  `--list`; result table and the assertion and lock reports as today
- [X] T012 Register `scripts/test_check_report.sh` as the `check-report-tests` item (log
  `.dev/logs/check-report-tests-latest.log`, own budget `FIN_CHART_CHECK_REPORT_BUDGET` 20 s; research D10) and
  confirm T005–T007 now pass; if a budget is exceeded, stop and ask the owner
- [X] T013 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass (this is the first run that includes both
  integration platforms)

**Checkpoint**: one item list; `scripts/check.sh` runs every local item, integration included

---

## Phase 3: User Story 1 - GitHub runs the automated checks on every pushed change (Priority: P1) 🎯 MVP

**Goal**: one `ci/<item>` check per CI item on every push and pull request, plus `ci/integration-web` and
`ci/session-log`

**Independent Test**: the workflow runs exactly `scripts/check.sh --only <item>` per item (W2) and `--only` runs one
item (K2), so a broken item reddens only its own check (SC-002, SC-003 by construction); shown once on GitHub (T022)

### Tests for User Story 1

- [X] T014 [P] [US1] Dart tests W1–W5 and W7 in `test/tool/check_items_test.dart`: triggers and concurrency, matrix
  from `scripts/check_items.sh --ci-json`, job names `ci/${{ matrix.item }}` running only `scripts/check.sh --only`,
  `ci/integration-web`, `ci/session-log` on pull requests into `develop`, `permissions: contents: read`, no `secrets.`,
  every `uses:` an `actions/*` action pinned to a 40-character SHA, Flutter from `dev_config/flutter-version`, a git
  identity set before the script-test items (reads `.github/workflows/checks.yml` as text)
- [X] T015 [P] [US1] Cases H6 in `scripts/test_git_hooks.sh`: `check_session_log.sh --base <rev> --head <rev>` exits 0
  when the branch changed `docs/SESSION_LOG.md` since the merge base, 1 naming the file otherwise
- [X] T016 [P] [US1] Case in `scripts/test_integration_test.sh`: a web group failing with HTTP 403 or 451 is marked
  `regional refusal (HTTP <code>)` in the summary (research D7)

### Implementation for User Story 1

- [X] T017 [US1] Add `--base` / `--head` to `dev_config/git/hooks/check_session_log.sh` (research D9)
- [X] T018 [US1] Mark regional refusals in the summary of `scripts/integration_test.sh`; where a source group's
  failure message lacks the HTTP status, add it to the case's message in `integration_test/src/source_groups.dart`
  (research D7)
- [X] T019 [US1] Create `.github/workflows/checks.yml` as research D2: `items` job (`--ci-json` output), matrix job
  `ci/<item>` (Flutter clone at `dev_config/flutter-version` cached with `actions/cache`, on `PATH` through `$GITHUB_PATH`,
  `git config --global user.name/user.email` with a fixed non-personal value, `scripts/check.sh --only`, logs uploaded
  with `actions/upload-artifact`), `ci/integration-web` (runner Chrome and chromedriver, policy file written with
  `sudo`), `ci/session-log` (pull requests into `develop`); actions pinned by SHA
- [X] T020 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass
- [X] T021 [US1] With the owner's go-ahead, push `020-github-ci-checks` to the current (private) `origin` and open a
  draft pull request into `develop`; read every `ci/*` result; fix what fails only on a clean machine (FR-012: fixed or
  reported, never excluded); record each `ci/integration-web` group result in research.md "Trial"
- [X] T022 [US1] Supplementary trial (done with the first run's evidence instead of a throwaway branch, owner
  decision 2026-12-01; research.md "Trial") (SC-003 is verified by T005/T006/T014): on a throwaway branch, one deliberately
  broken analyzer rule, unit test, language rule and script test, each turning exactly its own `ci/*` check red;
  record the run links in research.md "Trial"; delete the throwaway branch afterwards

**Checkpoint**: GitHub shows one check per item; MVP delivered

---

## Phase 4: User Story 2 - Local-only checks are reported to GitHub (Priority: P1)

**Goal**: every commit records its per-item results by tree; `git push` reports them as `local/<item>` and verifies
the pushed heads

**Independent Test**: K3 and R1–R6 with a fake `gh`; after every push `verify_pr_checks.sh` confirms every required
context and the 1-minute report time on GitHub (SC-004, SC-006)

### Tests for User Story 2

- [X] T023 [P] [US2] Cases K3 in `scripts/test_check_report.sh`: a full run with worktree = index and no untracked file
  writes `.dev/checks/<tree>.tsv` with `Local result record.item`, `Local result record.state`,
  `Local result record.summary` (≤ 140 characters) and `Local result record.time` (data-model.md); a dirty tree writes
  nothing and prints the reason; only the 200 newest records are kept
- [X] T024 [P] [US2] Cases R1–R6 in `scripts/test_check_report.sh` with a fake `gh` that logs its calls: one status per
  record line with `Local check report.context`, `Local check report.state`, `Local check report.description` and no
  `target_url` (data-model.md); a commit without a record posts nothing and is listed; `--after-push` waits until the
  commit is visible, gives up after `FIN_CHART_REPORT_WAIT` and appends `sha<TAB>push time` to `.dev/checks/pushes.tsv`;
  `--run` refuses a dirty tree; a failing `gh` leaves the unsent pairs in `report-latest.status`; two reporters at
  once keep both `pushes.tsv` lines and a complete `report-latest.*` (R6)
- [X] T025 [P] [US2] Cases V1–V5 in `scripts/test_check_report.sh` with a fake `gh` answering recorded GitHub
  responses: a head missing a required context, a `ci/*` completion after 15 minutes, a `local/*` status after 60 s,
  `mergeStateStatus` disagreeing with the contexts, each fails with the fields of data-model.md "Verification record"
  (`sha`, `missing`, `ci_minutes`, `local_seconds`, `blocked_ok`, `verified`); an unprotected base records
  `not protected` and skips V3; the newest head is waited for up to `FIN_CHART_VERIFY_WAIT`, then left `verified: no`
  for the next run; a `gh` failure is logged only; a second verifier exits at once while the first holds
  `.dev/checks/verify.lock`, and the first also verifies heads added after it started (V5)
- [X] T026 [US2] List every case of `scripts/test_git_hooks.sh` that tests the merge-only integration step, the
  merge-time session-log check or `sync_develop.sh`, with the reason each goes or changes (H1–H5), and get the owner's
  approval (Constitution III; approved on 2026-12-01: cases 3, 4, 5, 7, 15, 16, 17 removed, 1, 2, 8, 9, 10, 13, 18
  rewritten); then rewrite the hook cases: every commit (merges included) runs the full item list and
  is cancelled when it fails; no merge-only integration step and no session-log check in `pre-commit`; `pre-push`
  returns 0 at once with `gh` missing, prints a previous failed report and starts the reporter detached; no hook moves
  `develop`; H7: `git commit -a` records the tree of the temporary index and the checks run without git's repository
  variables (a check creating its own repository passes)

### Implementation for User Story 2

- [X] T027 [US2] Record results in `scripts/check.sh` after a full run with a clean tree (K3): write
  `Local result record.item`, `Local result record.state`, `Local result record.summary`, `Local result record.time`
  to `.dev/checks/<tree>.tsv` (data-model.md), prune to the 200 newest
- [X] T028 [US2] Create `scripts/report_checks.sh` (R1–R6; research D4): post `Local check report.context`
  (`local/<item>`), `Local check report.state`, `Local check report.description` per record line (data-model.md);
  `<rev>...`, `--after-push` (also appends to `.dev/checks/pushes.tsv` and then starts `scripts/verify_pr_checks.sh`
  detached), `--run`, repository from `origin`, `FIN_CHART_GH`, `.dev/logs/report-latest.{log,status}`
- [X] T029 [US2] Create `scripts/verify_pr_checks.sh` (V1–V5; research D14): write `Verification record.sha`,
  `Verification record.missing`, `Verification record.ci_minutes`, `Verification record.local_seconds`,
  `Verification record.blocked_ok`, `Verification record.verified` (data-model.md) to
  `.dev/logs/verify-latest.{log,status}`, waiting for the newest head (V1) and skipping V3 on an unprotected base
- [X] T030 [US2] Simplify `dev_config/git/hooks/pre-commit` to run `scripts/check.sh` for every commit (H1, H2; research
  D10), computing the tree with git's environment and running the checks without it (H7; research D4) and create `dev_config/git/hooks/pre-push` (H3, H4)
- [X] T031 [US2] Remove `dev_config/git/hooks/post-merge`, `post-commit` and `sync_develop.sh` (H5; research D8; the
  owner approved the matching test cases in T026)
- [X] T032 [US2] Show an unsent or failed report (`report-latest.status`) and a failed verification
  (`verify-latest.status`) with the resend command in `dev_config/claude/hooks/session_start.sh`, and start
  `scripts/verify_pr_checks.sh` detached there for heads still `verified: no`; then run
  `scripts/install_dev_config.sh -y`
- [X] T033 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass
- [X] T034 [US2] Commit (the hook records), push twice to `origin` (the second push verifies the first head): confirm
  `verify-latest.status` passes for the first head (SC-004, SC-006, and SC-001 once its `ci/*` finished); record in
  research.md "Trial"

**Checkpoint**: the pull request shows every `local/*` and `ci/*` check, verified automatically

---

## Phase 5: User Story 3 - GitHub refuses a pull request without a fully passing local report (Priority: P1)

**Goal**: the rewritten history published as a new public repository; `develop` and `main` protected, the
protection verified on every commit

**Independent Test**: P3 on every commit (`local/github-settings`) and V3 after every push (blocked exactly when a
required check is not green); `publish_audit.sh --repo` on the public repository finds nothing (SC-005, SC-007)

### Tests for User Story 3

- [X] T035 [P] [US3] Cases A1–A3 in `scripts/test_check_report.sh`: a planted repository (private key header, a token,
  `password=` with a value, `key.properties`, a non-noreply author) gives each finding with only 4 characters of a
  value and exit 1; a clean repository with only noreply addresses exits 0; `--repo` on a bare repository with a
  `refs/pull/1/head` ref scans that ref too
- [X] T036 [P] [US3] Cases P1–P3 in `scripts/test_check_report.sh` with a fake `gh`: `--show` builds
  `Required check set.contexts` for `develop` (with `ci/session-log`) and `main` (without), `Required check set.strict`
  `true` / `false`, `Required check set.enforce_admins` `true`, pull requests with 0 approvals, no force pushes or
  deletions (data-model.md), and prints the difference; `--apply` sends both PUTs; `--check` exits 1 on a difference,
  0 when equal, 3 when the fake `gh` is offline or signed out
- [X] T037 [P] [US3] Dart test in `test/tool/check_items_test.dart`: the required contexts of
  `scripts/github_protection.sh --show` (fake `gh`) equal the required items of `scripts/check_items.sh --list`
  (FR-009)

### Implementation for User Story 3

- [X] T038 [US3] Create `scripts/publish_audit.sh` (A1–A3; research D11)
- [X] T039 [US3] Create `scripts/github_protection.sh` (P1–P3; research D5; `--check` exit 3 when GitHub is unreachable): builds `Required check set.contexts`,
  `Required check set.strict`, `Required check set.enforce_admins` and the pull request rules (data-model.md) from
  `scripts/check_items.sh`
- [ ] T040 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass
- [ ] T041 [US3] With the owner's approval, install `git-filter-repo` (`uv tool install git-filter-repo`; research
  D13); push every local branch not on `origin` (research D13 step 1)
- [X] T042 [US3] Rewrite a mirror clone in `.dev/publish/` to the owner's noreply address and drop `refs/pull/*`
  (research D13 steps 2–4); run `scripts/publish_audit.sh --repo .dev/publish/fin_chart.git` and show the owner the
  output (step 5); stop on any finding
- [X] T043 [US3] After the owner confirms: rename the old repository to `fin_chart-archive` (private), create the new
  public `fin_chart` with default branch `develop`, push `develop`, `main` and `020-github-ci-checks` (research D13
  step 6); run `scripts/publish_audit.sh --repo <public URL>`: 0 findings (step 7, A4, SC-007)
- [X] T044 [US3] Switch the local repository: `origin` → the new URL, each local branch reset to its rewritten
  counterpart, `user.email` = noreply; ask the owner to turn on "Block command line pushes that expose my email"
  (research D13 step 8)
- [X] T045 [US3] Create `docs/history-rewrite.md`: reason and date, the audit output of T043, the table old SHA → new
  SHA for every SHA cited in `docs/` and `specs/` (from `filter-repo/commit-map`; research D13 step 9)
- [ ] T046 [US3] Run `scripts/github_protection.sh`, show the owner the planned protection, then `--apply` after the
  owner confirms; add the `github-settings` item (`where: local`, `required: local`; research D14) to
  `scripts/check_items.sh` and apply again so it is required; reopen the 020 pull request in the new repository
- [ ] T047 [US3] Supplementary trials, recorded in research.md "Trial": a direct push to `develop` is refused; the 020
  pull request is blocked while a `local/*` check is missing (a commit made with a dirty working tree, so nothing was
  recorded) and allowed once `scripts/report_checks.sh --run HEAD` reported; `verify-latest.status` agrees (V3)
- [ ] T048 [US3] Run `scripts/check.sh` (now including `github-settings`); on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: public repository with protected `develop` and `main`; the protection and the gating are verified
automatically

---

## Phase 6: User Story 4 - The two flows are documented (Priority: P3)

**Goal**: README and CLAUDE.md say which check runs where, kept true by a test

**Independent Test**: remove a row from README's check table: `check_items_test.dart` fails (spec US4)

### Tests for User Story 4

- [ ] T049 [P] [US4] Dart test D1 in `test/tool/check_items_test.dart`: README's check table has one row per item of
  `scripts/check_items.sh --list`, with where it runs, whether it is required and its log
- [ ] T050 [P] [US4] Extend `test/tool/readme_test.dart` (D2): the layout names `scripts/check_items.sh`,
  `report_checks.sh`, `verify_pr_checks.sh`, `github_protection.sh`, `publish_audit.sh`, `test_check_report.sh`,
  `.github/workflows/` and `dev_config/flutter-version`

### Implementation for User Story 4

- [ ] T051 [US4] README: a section "Checks: local and on GitHub" with the check table, the commit → push → pull request
  → merge flow, the resend command, the verification log, and the layout entries of T050 in `README.md`
- [ ] T052 [US4] CLAUDE.md: "Common Commands" (new scripts, `check.sh --only / --list`), "Development Workflow" and
  "Git Branches" rewritten for per-commit checks, reports, verification, pull requests merged on GitHub and no
  `develop` sync, the architecture lines of the new scripts and `.github/`, and the new logs in `CLAUDE.md`
- [ ] T053 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T054 Update `specs/architecture.md` as listed in plan.md Design Delta: principle row "Automated verification
  only", the tooling component diagram, a Decision Log entry for 020
- [ ] T055 [P] Add a note to `specs/014-integration-tests/contracts/integration-run.md` "Merge hook" pointing to 020
  (per-commit runs), and add 020 to the index in `specs/README.md`
- [ ] T056 With the trial results of research.md, ask the owner whether `ci/integration-web` becomes required; apply the
  answer in `scripts/check_items.sh` (and `scripts/github_protection.sh --apply` if it changes)
- [ ] T057 Dual design documents: update `format-comparison.md` with what the implementation actually changed and the
  Verdict; record divergences in the Decision Log of `legacy-design.md`
- [ ] T058 Update `CLAUDE.md` if commands, conventions or the architecture summary changed since T052
- [ ] T059 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] T060 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass; push, and merge the 020 pull request on
  GitHub when the owner asks and every required check is green

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: T001 (constitution) before T030 (hook change) at the latest; T002 follows T001
- **Foundational (Phase 2)**: blocks all stories (item list, `check.sh`)
- **US1 (Phase 3)**: after Phase 2; T021–T022 need a push to the current `origin` (owner go-ahead)
- **US2 (Phase 4)**: after Phase 2; T034 needs the pull request of T021
- **US3 (Phase 5)**: after US1 and US2 (protection requires the `ci/*` and `local/*` checks to exist, or every pull
  request would be blocked forever); T041–T047 strictly in order, each external step after the owner confirms
- **US4 (Phase 6)**: after US1–US3 (documents describe the final flow)
- **Documentation and Handoff (Phase 7)**: last

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Scripts before hooks, hooks before pushes, pushes before trials
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Phase 2: T005, T006, T007 (different files; T006/T007 share a file: write in one sitting); T010 next to T008/T009
- US1: T014, T015, T016
- US2: T023, T024, T025 (same file: write in one sitting)
- US3: T035/T036 (same file) and T037
- US4: T049, T050

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1 and Phase 2
2. Phase 3: GitHub checks on the private repository
3. **STOP and VALIDATE**: one check per item, failures attributed to the right check; report to the owner

### Incremental Delivery

1. US1 → checks visible on GitHub
2. US2 → local results visible on GitHub, verified after every push
3. US3 → public repository, protection enforces both and is verified on every commit
4. US4 → documents and their test

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each commit from T013 on takes the full check plus both integration platforms (owner-accepted, research D10)
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Never send the owner's personal e-mail address to any service; the mailmap file of T042 stays in `.dev/publish/`
