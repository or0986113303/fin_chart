# Implementation Plan: Commit Checks Chosen by the Kind of Change

**Branch**: `021-commit-checks-by-change` | **Date**: 2026-12-02 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/021-commit-checks-by-change/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

The pre-commit hook hands `scripts/check.sh` the parent tree next to the committed tree. `check.sh` derives the commit's
kind (documents only, code only, both, none) from the paths that differ, and for each item that checks only the
unchanged kind it carries the parent tree's recorded success instead of running it, as a `success` line that names the
tree where the item ran. The item list gains a `changes` field; the language check (under a second) stays one item that
runs for every kind; the tests that compare documents with code move to `test/consistency/` and become the `consistency`
item, also run for every kind. Manual runs, `--only`, `report_checks.sh --run` and GitHub never carry anything. The branch
protection and the constitution follow, both with the owner's approval.

## Technical Context

**Language/Version**: Bash (development scripts), Dart 3 / Flutter (stable) for the moved tests; see `pubspec.yaml`

**Primary Dependencies**: git (`diff-tree`, `rev-parse`, `diff`), the existing check scripts; no new package

**Storage**: `.dev/checks/<tree>.tsv` result records (020 format, unchanged); no app storage

**Testing**: script tests in throwaway repositories (`scripts/test_check_report.sh`, `scripts/test_git_hooks.sh`) and
`flutter test` (`test/consistency/`); `scripts/check.sh` runs all of them

**Target Platform**: the development machine (WSL) and GitHub Actions; the app is not changed

**Project Type**: development tooling of a Flutter app

**Performance Goals**: pass conditions are which items run (SC-001: 2 of 16 on a documents-only commit; SC-002: every
item plus `consistency` otherwise); the times (under 2 minutes, at most about 60 s more) are expected effects, measured and
recorded, not pass conditions (research D10)

**Constraints**: Constitution III (no check weakened; carried results only for identical content); the `check-report-tests`
budget of 20 s (020 D10)

**Scale/Scope**: 16 local items (15 today plus `consistency`); 6 scripts, 3 moved tests

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass (spec, Design Delta and dual design documents on `021-commit-checks-by-change`; owner confirmation pending) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach is listed with the `integration_test` group that covers it; development tooling that calls external tools or services has script tests with fake tools plus automated verification against the real service where one exists; manual checks only supplement | pass (every contract rule names its test; git is used for real in throwaway repositories; the GitHub side keeps its 020 verification: `github-settings` and `verify_pr_checks.sh`); no new wrapper |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass with approvals: an item is carried only for identical content, so no check is weakened in effect, but the constitution text "every commit runs the full check" must be amended first (FR-011, `/speckit-constitution`, owner approval); the assertion `hasLength(6)` in `check_items_test.dart` becomes `hasLength(7)` (an extension, shown in the assertion report); the language check is unchanged and runs on every commit |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A (no package) |

Post-design re-check: unchanged; the amendment is a task before the first implementation commit.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Design Principles "Automated verification only", development checks in the
component diagram, the hook edge), `specs/020-github-ci-checks/` (research D1, D4, D10; data model "Check item", "Local
result record"; contract K, H, C, P), `specs/003-i18n-language-setting/contracts/language-selector.md`,
`specs/014-integration-tests/` (budgets of the script tests), `.specify/memory/constitution.md` 2.2.0.

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `check.sh` runs every local item of `check_items.sh` for every commit; one `language` item; `readme_test`, `check_items_test`, `integration_manifest_test` inside `test` | `check.sh` classifies the commit and carries results of unchanged kinds; items carry `changes` (`language` and `consistency`: both); `consistency` item from `test/consistency/` | changed: `scripts/check.sh`, `scripts/check_items.sh`, `scripts/test.sh`, `dev_config/git/hooks/pre-commit`; moved: three tests to `test/consistency/`; tests: `test_check_report.sh`, `test_git_hooks.sh` |
| Flows | hook → `check.sh` with the committed tree → every item → record | hook → `check.sh` with committed and parent trees → kind → run or carry per item → record | the record format, `report_checks.sh`, `verify_pr_checks.sh` and the workflow file are unchanged (the matrix follows `--ci-json`) |
| Classes | — | — | no Dart class in `lib/` changes; `CheckItem` in `check_items_test.dart` gains `changes` |
| Stored data | `.dev/checks/<tree>.tsv` lines `item state summary time` | same format; carried lines are `success` with a `skipped: …` summary | none for the app; new log `consistency-latest.log` |
| GitHub | required contexts of 020 | adds `local/consistency` and `ci/consistency`; nothing removed | `scripts/github_protection.sh --apply` after owner approval, before the commit that changes the list (research D8) |

**Conflicts with the current design**: constitution 2.2.0 Development Workflow ("Every commit runs the full check and the
integration tests") and architecture "Automated verification only" ("run with every other check item by the pre-commit
hook for every commit"); resolved by the amendment (FR-011) and the architecture update.

**`specs/architecture.md` update required**: yes: Design Principles "Automated verification only", the development-check
nodes (`check`, `checkLang`, the hook edge label) and the change log entry.

## Project Structure

### Documentation (this feature)

```text
specs/021-commit-checks-by-change/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/commit-checks.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
scripts/
├── check.sh               # kind, run-or-carry, carried lines
├── check_items.sh         # changes field; consistency item
├── test.sh                # --consistency; --no-timing leaves test/consistency out
├── test_check_report.sh   # B, D rules
└── test_git_hooks.sh      # H8
dev_config/git/hooks/pre-commit   # hands over FIN_CHART_PARENT_TREE
test/consistency/                 # moved from test/tool/
├── readme_test.dart
├── check_items_test.dart  # changes field, README column, new items
└── integration_manifest_test.dart
README.md, CLAUDE.md, specs/architecture.md, specs/README.md, .specify/memory/constitution.md
```

**Structure Decision**: development tooling only; no file under `lib/` changes.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
| --- | --- | --- |
| Constitution 2.2.0 "every commit runs the full check" | documents-only commits re-run minutes of checks on identical code | keeping the full run contradicts the owner's request; a skip switch would weaken checks (Constitution III), carried results of identical content do not |
