# Implementation Plan: Bug fix: the dev setup re-adds forced merge commits on develop and main

**Branch**: `031-fix-no-ff-merge-option` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/031-fix-no-ff-merge-option/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

`scripts/install_dev_config.sh` stops writing `branch.develop.mergeOptions` / `branch.main.mergeOptions = --no-ff`,
removes them when an earlier run left them, and sets the repository's `pull.ff = only` (research D1-D3). Its header
comment and printed summary say why. New cases in `scripts/test_git_hooks.sh` run the real install script in throwaway
repositories with a remote and prove: no forced merge setting after a fresh or repeated run, the old setting removed,
a pull after a GitHub-side merge only fast-forwards and runs no hook, a pull that would need a merge is refused, an
explicit merge on a work branch still makes a merge commit and runs the merge hook (D4). CLAUDE.md says to update the
local branch with `git pull --ff-only` (D5).

## Technical Context

**Language/Version**: Bash (development tooling); no Dart change

**Primary Dependencies**: git, rsync (already required by the install script); no package (Constitution IV)

**Storage**: the repository-local git configuration (`.git/config`): `branch.develop.mergeOptions`,
`branch.main.mergeOptions` removed, `pull.ff` set; no app storage

**Testing**: `scripts/test_git_hooks.sh` (item `git-hook-tests`, runs locally and on GitHub); `scripts/check.sh`

**Target Platform**: the development machine (WSL) and GitHub's runners (the test item)

**Project Type**: development tooling of the Flutter project

**Performance Goals**: N/A; the added cases keep `added-checks-time` (integration-script-tests + git-hook-tests,
budget 20 s, currently 15 s) within budget: they use local throwaway repositories only

**Constraints**: never touch the owner's global git configuration; never weaken a hook (Constitution III)

**Scale/Scope**: one script (about 10 lines), one test script (about 10 cases), CLAUDE.md, README if it mentions the
setting, architecture Decision Log

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass (spec with reproduction; confirmation follows the dual design documents) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); development tooling that calls external tools or services has script tests with fake tools plus automated verification against the real service where one exists; manual checks only supplement | pass: FR-001-FR-007, US1-US2 and SC-001-SC-003 are cases of `scripts/test_git_hooks.sh`: FR-001-FR-006 run the real install script and real git in throwaway repositories (the full check is the existing fake), FR-007 reads CLAUDE.md and the install script of the repository (read only); no external service, no wrapper |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: the hooks and `core.hooksPath` stay; the removed setting forced merge commits only for merges that protection already refuses to push (research D1); explicit merges still run the merge hook (tested) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A |

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (development checks, Decision Log 020), `specs/020-github-ci-checks/`
(protection, merges on GitHub, research D8), `specs/014-integration-tests/` (merge hook origin of `--no-ff`), CLAUDE.md
"Git Branches", the project memory note of 2026-12-06 (setting removed by hand, re-added by the script).

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `scripts/install_dev_config.sh` sets `core.hooksPath` and `--no-ff` for `develop` / `main`; no test covers its git settings | the script sets `core.hooksPath` and `pull.ff = only` and removes the two `mergeOptions` | changed: `scripts/install_dev_config.sh`, `scripts/test_git_hooks.sh`; no file added or removed |
| Flows | after a GitHub merge, `git pull` on `develop` builds a local merge commit and runs the full check | `git pull` (or `git pull --ff-only`) moves the branch to GitHub's state with no commit and no hook; a pull needing a merge is refused; `git merge develop` on a work branch unchanged | CLAUDE.md "Git Branches" wording |
| Classes | none | none | none |
| Stored data | `.git/config`: `branch.develop.mergeoptions`, `branch.main.mergeoptions` = `--no-ff` | `.git/config`: no `mergeoptions` for `develop` / `main`; `pull.ff = only` | the next run of the script cleans existing repositories; nothing else migrates |

**Conflicts with the current design**: none. The forced merge commit belonged to the local merge flow that 020 replaced
(research D1); architecture.md never described it.

**`specs/architecture.md` update required**: yes, Decision Log only (031); the component diagram names no git setting.

## Project Structure

### Documentation (this feature)

```text
specs/031-fix-no-ff-merge-option/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/
│   └── install-git-settings.md
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
scripts/install_dev_config.sh   # git settings: core.hooksPath, pull.ff only, mergeOptions removed
scripts/test_git_hooks.sh       # new cases G1-G9 of contracts/install-git-settings.md, the script header,
                                # outside a git repository, and the documents of FR-007 (CLAUDE.md)
CLAUDE.md                       # "Git Branches": git pull --ff-only after a GitHub merge
specs/architecture.md           # Decision Log (031)
```

**Structure Decision**: the git settings stay inside `install_dev_config.sh` (no new script); the tests run the real
script in a throwaway repository with empty `dev_config/claude/` and `dev_config/vscode/` and a copy of the real git
hooks, so the tested code is exactly what the owner runs (research D4).

## Complexity Tracking

No violations.
