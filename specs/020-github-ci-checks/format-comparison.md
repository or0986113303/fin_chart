# Format Comparison: Separate GitHub and Local Test Flows

- Feature: `specs/020-github-ci-checks/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/check-flows.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the "Implementation Scope" actual column
> and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| One GitHub check per item (FR-002, SC-003) | found | found | |
| Local results per item on push (FR-006, SC-006) | found | found | |
| Results bound to the checked content (FR-007) | found (tree key, clean-tree rule) | found | |
| Report failure never blocks a push (FR-008) | found (status file, resend command, pre-push notice) | found | Spec Kit names how the owner is told |
| Protection with local items required (FR-009) | found | found | |
| Audit before publishing (FR-010) | found (rules, exit codes) | found (open item: e-mail in history) | |
| New public repository with rewritten history (FR-016) | found (research D13, nine steps, SHA map) | found (resolved open item, no steps) | the pull request ref problem was found while answering the owner, in neither format first |
| Web integration on GitHub (FR-013) | found (trial table) | found (open item) | |
| Merge flow under protection (FR-014) | found (`strict` per branch) | found | |
| Every commit runs every item (FR-015) | found | found | |
| Flutter version pin (FR-004) | found (`flutter-version` item) | found (no check named) | legacy has no local check of the pin |
| Session-log rule on GitHub | found (`ci/session-log`) | found (one line) | |
| Rebased commits without results | found (`--run`) | missing | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Reporting mechanism | detached reporter after pre-push | same (option A) | no | |
| Merge flow | GitHub, `strict` on develop only | GitHub, up to date on develop | no | |
| Timing tests on GitHub | unrequired `ci/test-timing` | same | no | |
| Item list format | bash file with `--list` / `--ci-json` | "check item list" (format open) | partly | |
| Integration after an earlier failure | skipped (`not run`) | not stated | yes | |

Alternatives considered: Spec Kit: 2–4 per decision in research D1–D11 vs Legacy: 2–3 options for three decisions.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `scripts/check_items.sh` | yes | yes | |
| `scripts/check.sh` | yes | yes | |
| `scripts/test.sh` | yes | no | |
| `scripts/_env.sh` | yes | no | |
| `scripts/integration_test.sh` | yes | yes | |
| `scripts/report_checks.sh` | yes | yes | |
| `scripts/github_protection.sh` | yes | yes | |
| `scripts/publish_audit.sh` | yes | yes | |
| `scripts/test_check_report.sh` | yes | yes (unnamed) | |
| `scripts/test_git_hooks.sh` | yes | yes | |
| `dev_config/git/hooks/*` | yes | yes | |
| `dev_config/flutter-version` | yes | yes (unnamed) | |
| `.github/workflows/checks.yml` | yes | yes | |
| `test/tool/check_items_test.dart`, `readme_test.dart` | yes | yes (unnamed) | |
| README, CLAUDE.md, architecture, constitution | yes | yes | |

Diagrams: the legacy flow diagram shows the whole commit → push → merge path in one picture, which the Spec Kit
documents spread over research D4, D8 and the data-model state sketch.

## Effort

- Spec Kit documents: about 5 files, the bulk in research (12 decisions) and the contract (31 rules); legacy: one file.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: (after `/speckit-analyze`)

## Verdict

(after implementation)
