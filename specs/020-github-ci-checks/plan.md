# Implementation Plan: Separate GitHub and Local Test Flows with Checks GitHub Can Confirm

**Branch**: `020-github-ci-checks` | **Date**: 2026-12-01 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/020-github-ci-checks/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Two flows with one item list. Locally, the pre-commit hook runs every check item for every commit (the full check and,
new, both integration platforms) and records the per-item results under the commit's tree; `git push` reports them to
GitHub as one commit status per item (`local/<item>`) through a detached reporter. On GitHub, a workflow runs the items
that need no device as one job per item (`ci/<item>`; the web integration tests ran there during the trial and moved to
the local flow, T056) and the
session-log rule for pull requests into `develop`. The history is rewritten to the owner's GitHub noreply address and
published as a new public repository after an audit (the old private one is kept as an archive), so `develop` and
`main` can be protected: changes only through pull requests whose required checks (every local item, the CI items)
are green; merges move to GitHub, and the local merge-time steps (integration on merge, session-log on merge,
"develop follows main") are replaced. The GitHub side is verified without a person: the protection is compared with
the plan on every commit (`local/github-settings`) and every pushed head of a pull request is checked for its
contexts, timings and blocked state after the next push (`scripts/verify_pr_checks.sh`). Research:
[research.md](research.md) D1–D14.

## Technical Context

**Language/Version**: Bash (scripts and git hooks), Dart 3 (tests of the item list and documents), GitHub Actions
workflow YAML; Flutter 3.50.0 stable pinned in `dev_config/flutter-version`

**Primary Dependencies**: no new package. GitHub's own actions (`actions/checkout`, `actions/cache`,
`actions/upload-artifact`, pinned by SHA; research D2); `gh` (already installed) for statuses and protection;
`git-filter-repo` (development tool, installed with `uv tool install`, used once for the rewrite; research D13)

**Storage**: `.dev/checks/<tree>.tsv` (local results, not committed), `.dev/logs/report-latest.*`; no app storage change

**Testing**: new `scripts/test_check_report.sh` (fake `gh`, fake item commands, throwaway repositories), extended
`scripts/test_git_hooks.sh`, new `test/tool/check_items_test.dart`, extended `test/tool/readme_test.dart`; all run by
`scripts/check.sh`

**Target Platform**: the owner's WSL machine (local flow) and GitHub-hosted `ubuntu-latest` runners (GitHub flow)

**Project Type**: development tooling of the Flutter project

**Performance Goals**: GitHub checks of a pull request within 15 minutes (SC-001); local reports visible within
1 minute of `git push` (SC-006); the added script tests stay within the `added-checks-time` budget (20 s)

**Constraints**: no secret in the workflow; no third-party action; nothing skips a check (Constitution III); the
public repository is created only after the audit of the rewritten history and the owner's confirmation; the owner's
personal e-mail address never reaches the public repository (no old pull request refs, research D13)

**Scale/Scope**: 16 items (14 local, `session-log` on GitHub, `github-settings` once protected); 2 protected
branches; 0 files in `lib/`

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec on `020-github-ci-checks` with 5 clarifications; Design Delta below; design to be confirmed by the owner before tasks | pass |
| II. Testability First | Every contract rule (C1–C3, K1–K5, R1–R6, H1–H7, P1–P4, V1–V5, A1–A4, W1–W7, D1–D2) has a script or Dart test with fakes. Every success criterion is verified without a person: SC-001, SC-004, SC-005, SC-006 by `verify_pr_checks.sh` after every push and `local/github-settings` on every commit (research D14); SC-002, SC-003 by construction (W2 + K2); SC-007 by `publish_audit.sh --repo` on the public repository. The GitHub trials of the tasks only supplement them. No Dart wrapper is added, so no new `integration_test` group; tooling that calls GitHub follows the emulator / device script precedent (fake tools + real-service verification), written into Principle II by the amendment | pass; wrappers: no new wrapper |
| III. Never Weaken Checks | Nothing removed or loosened: the merge-time integration run becomes a per-commit run (stricter); the merge-time session-log check becomes a required GitHub check; timing tests stay required locally (`local/test-timing`) and are only *added* as information on GitHub (D6, approved by the owner on 2026-12-01); `ci/integration-web` starts unrequired until the trial (spec edge case) while `local/integration-web` is required; `sync_develop.sh` is not a check. Tests of the removed merge-only behaviour (`test_git_hooks.sh` merge cases) and of `sync_develop.sh` are removed or rewritten only after the owner approved the list of cases and the reason (Constitution III: approval before the change), and appear in the assertion report; no budget is raised (`check-report-tests` has its own, research D10) | pass (owner approval per task T026 / T031) |
| IV. Minimal Dependencies | No package; three GitHub-owned actions (research D2) and the one-time development tool `git-filter-repo` (research D13), each with its reason | pass |

Constitution text changes (D12): Principle II and Development Workflow say the merge hook runs the integration tests
before merges; this feature moves them to every commit and adds GitHub protection. Amendment 2.1.0 → 2.2.0 through
`/speckit-constitution` with the owner's approval, as a task before the hook change lands.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (principle "Automated verification only", tooling component diagram),
`specs/014-integration-tests/` (merge hook, `contracts/integration-run.md` "Merge hook"),
`specs/004-dev-guardrails/` (pre-commit and session-log hooks), `specs/019-fix-readme-emulator/contracts/readme.md`
(R9 layout rule), `.specify/memory/constitution.md` 2.1.0, CLAUDE.md "Git Branches".

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Local only: `scripts/check.sh` (9 steps hard-coded), pre-commit / pre-merge-commit hooks, integration on merges into `develop` / `main`, `check_session_log.sh` on merges, `sync_develop.sh` (post-merge / post-commit) | Item list `scripts/check_items.sh`; `check.sh` driven by it (+ `--only`, `--list`, recording); `scripts/report_checks.sh`; `pre-push` hook; `scripts/github_protection.sh`; `scripts/publish_audit.sh`; `.github/workflows/checks.yml`; `dev_config/flutter-version` | Added: `scripts/check_items.sh`, `scripts/report_checks.sh`, `scripts/github_protection.sh`, `scripts/publish_audit.sh`, `scripts/test_check_report.sh`, `dev_config/git/hooks/pre-push`, `dev_config/flutter-version`, `.github/workflows/checks.yml`, `test/tool/check_items_test.dart`. Added too: `scripts/verify_pr_checks.sh` (D14). Changed: `scripts/check.sh`, `scripts/test.sh` (`--timing-only`, `--no-timing` for the split items), `scripts/_env.sh` (`FIN_CHART_FLUTTER_HOME`), `dev_config/git/hooks/pre-commit`, `check_session_log.sh`, `scripts/test_git_hooks.sh`, `scripts/integration_test.sh` (regional refusal in the summary, D7), `integration_test/src/source_groups.dart` (HTTP status in a source group's failure message where missing, D7), `dev_config/claude/hooks/session_start.sh` (unsent reports, failed verification), `test/tool/readme_test.dart`. Removed: `dev_config/git/hooks/post-merge`, `post-commit`, `sync_develop.sh` |
| Flows | Commit → check.sh; merge into develop/main → check.sh + session log + integration; merge into main → develop fast-forwarded; push = plain push | Commit (merges included) → every item incl. integration → record by tree; push → detached reporter → `local/*` statuses; GitHub → `ci/*` jobs, `ci/session-log`; merge on GitHub when required checks are green; release by pull request `develop` → `main` | Hooks and scripts above; CLAUDE.md "Git Branches" and "Development Workflow" rewritten |
| Classes | — (no Dart class) | `test/tool/check_items_test.dart` reads scripts and files only | No `lib/` change |
| Stored data | `.dev/logs/*` | + `.dev/checks/<tree>.tsv` (200 newest), `.dev/logs/report-latest.{log,status}`; GitHub: commit statuses, branch protection | `.dev/` is ignored already; no app data |
| Repository | Private `fin_chart`, 150 commits with the owner's personal address, `refs/pull/1/head` | New public `fin_chart` with the rewritten history (noreply address); old one renamed `fin_chart-archive`, private; every SHA changes | Added: `docs/history-rewrite.md` (reason, old → new SHA table for SHAs cited in `docs/` and `specs/`, audit output); local `origin`, branches and `user.email` switched (research D13) |

**Conflicts with the current design**:

- 014 "Merge hook" contract (integration before merges into `develop` / `main`): superseded by per-commit runs (owner
  decision 2026-12-01, FR-015); 014's contract gets a note pointing here.
- CLAUDE.md / 2026-11-30 agreement "merge locally, push": superseded by merges on GitHub (FR-014).
- `sync_develop.sh` ("develop = main after a release"): dropped; `develop` and `main` differ by `main`'s merge commits
  (research D8).
- Constitution 2.1.0 wording (merge hook runs integration): amended to 2.2.0 (D12).
- Commit SHAs cited in `docs/SESSION_LOG.md`, `specs/*` and the memory notes refer to the old history after the
  rewrite; they are left as written and resolved through `docs/history-rewrite.md` (research D13).

**`specs/architecture.md` update required**: yes: the principle row "Automated verification only" (per-commit
integration, GitHub checks), the tooling component diagram (item list, reporter, pre-push, workflow, protection), and a
Decision Log entry for 020.

## Project Structure

### Documentation (this feature)

```text
specs/020-github-ci-checks/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/check-flows.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md
└── format-comparison.md
```

### Source Code (repository root)

```text
.github/workflows/checks.yml        # new: GitHub flow (D2)
.github/workflows/session-log.yml   # new: ci/session-log, pull requests into develop only (D2)
dev_config/
├── flutter-version                 # new: Flutter pin (D3)
└── git/hooks/
    ├── pre-commit                  # every local item for every commit
    ├── pre-push                    # new: starts the reporter
    ├── check_session_log.sh        # --base / --head for CI
    └── post-merge, post-commit, sync_develop.sh   # removed
scripts/
├── check_items.sh                  # new: the item list (D1)
├── check.sh                        # driven by the list; --only, --list, recording
├── test.sh                         # --no-timing / --timing-only
├── _env.sh                         # FIN_CHART_FLUTTER_HOME
├── integration_test.sh             # regional refusal marked in the summary
├── report_checks.sh                # new: local results → GitHub statuses (D4)
├── github_protection.sh            # new: branch protection (D5)
├── publish_audit.sh                # new: audit before publishing (D11)
├── verify_pr_checks.sh             # new: GitHub-side verification after every push (D14)
├── test_check_report.sh            # new: tests of the four new scripts
└── test_git_hooks.sh               # rules H1–H7
integration_test/src/source_groups.dart   # HTTP status in failure messages where missing (D7)
dev_config/claude/hooks/session_start.sh  # shows unsent reports and failed verifications
test/tool/
├── check_items_test.dart           # new: C1–C3, W1–W5, W7, D1, required set (FR-009)
└── readme_test.dart                # layout and check table
docs/history-rewrite.md              # new: rewrite record and SHA map (D13)
README.md, CLAUDE.md, specs/architecture.md, specs/README.md, .specify/memory/constitution.md
```

**Structure Decision**: tooling only; the item list is the single source for the local run, the CI matrix, the
reports and the protection (research D1).

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| The `gh` calls (statuses, protection) are not covered by `scripts/integration_test.sh` | They talk to GitHub, not to the app; the integration runner tests the app on a device and in a browser | A GitHub integration group would post statuses to real commits from every test run; instead fake-`gh` tests cover the calls and `verify_pr_checks.sh` / `local/github-settings` verify the real service automatically (research D14) |
| Detached background reporter in `pre-push` | GitHub refuses statuses for commits it does not have yet, and git has no post-push hook | Synchronous posting fails with 422; a push wrapper replaces plain `git push`, which the owner chose |
