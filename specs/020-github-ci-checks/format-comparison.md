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
| Automated verification of the GitHub side (FR-017, Constitution II) | added after `/speckit-analyze` (C1): `github-settings`, `verify_pr_checks.sh` | missing (test plan: "the feature's own pull request shows every check") | both formats first relied on manual trials |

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
| `scripts/check_items.sh` | yes | yes | yes (added; `--required` added during T025) |
| `scripts/check.sh` | yes | yes | yes |
| `scripts/test.sh` | yes | no | yes |
| `scripts/_env.sh` | yes | no | no (changed in T010, reverted after the first GitHub run) |
| `scripts/integration_test.sh` | yes | yes | yes |
| `scripts/report_checks.sh` | yes | yes | yes |
| `scripts/github_protection.sh` | yes | yes | yes |
| `scripts/publish_audit.sh` | yes | yes | yes |
| `scripts/verify_pr_checks.sh` | yes (after analyze) | no | yes |
| `tool/verify_checks.dart`, `test/tool/verify_checks_test.dart` | no | no | yes (added in T025: no `jq` on the owner's machine) |
| `scripts/check_flutter_version.sh` | no (an item, no file named) | no | yes |
| `integration_test/src/source_groups.dart` | yes (after analyze) | no | no (the failure messages already carried the status) |
| `dev_config/claude/hooks/session_start.sh`, `scripts/session_show.sh` | yes / no | no | yes / yes |
| `scripts/install_dev_config.sh` | no | no | yes (its hook descriptions) |
| `scripts/test_check_report.sh` | yes | yes (unnamed) | yes |
| `scripts/test_git_hooks.sh`, `scripts/test_integration_test.sh` | yes / no | yes / no | yes / yes |
| `dev_config/git/hooks/*` | yes | yes | yes (pre-commit, pre-push, check_session_log.sh; post-merge, post-commit, sync_develop.sh removed) |
| `dev_config/flutter-version` | yes | yes (unnamed) | yes |
| `.github/workflows/checks.yml`, `session-log.yml` | yes / no | yes / no | yes / yes (session-log moved to its own workflow in T019) |
| `test/tool/check_items_test.dart`, `readme_test.dart` | yes | yes (unnamed) | yes |
| `docs/history-rewrite.md` | yes (after the owner's choice A) | no | yes |
| README, CLAUDE.md, architecture, constitution, templates, 014 contract, specs index | yes | yes (no templates) | yes |

Diagrams: the legacy flow diagram shows the whole commit → push → merge path in one picture, which the Spec Kit
documents spread over research D4, D8 and the data-model state sketch.

## Effort

- Spec Kit documents: about 5 files, the bulk in research (14 decisions) and the contract (43 rules); legacy: one file.
- Issues found by `/speckit-analyze` (2 critical, 1 high, 4 medium, 4 low; all fixed on 2026-12-01): manual-only
  verification of success criteria (C1) and test removal without prior approval (C2) were in both formats; the
  `session-log` list membership (M1) and the budget composition (M3) were Spec Kit only; the legacy document did not
  catch any of them. The second analysis (1 high, 2 medium, 4 low) found that the protection comparison
  needed GitHub on every commit (F1, owner chose "not verified" over failing) and that the merged head could go
  unverified (F3); neither format had foreseen them.

## Verdict

- **Which document predicted the implementation better**: the Spec Kit documents. They named 21 of the 25 changed
  files or groups (4 only after `/speckit-analyze`); the legacy document named 13. The contract's rule tables turned
  directly into test cases (115 cases in `test_check_report.sh` and `test_git_hooks.sh`, 2 in
  `test_integration_test.sh`, 35 Dart tests), which the legacy test plan did not reach.
- **What the other format caught that this one missed**: the legacy flow diagram showed the whole commit → push →
  merge path at once, and its option table made the reporting trade-off (background reporter against git notes and a
  push wrapper) easier to see than research D4. Neither format predicted the problems that only running the flow
  found: the inherited `GIT_INDEX_FILE` and `FIN_CHART_RECORD_TREE`, the hook committed as `100644` on a
  `core.fileMode false` mount, the job-wide variable leaking into a hook test, the CORS-less regional refusal in the
  browser, GitHub's e-mail privacy setting refusing pushes, and the refused push confusing the verifier.
- **Recommendation**: keep both. Add to the plan template a line asking which external services the feature depends on
  in which region and from which machine (runner, owner), and whether file modes survive the repository's mount; both
  questions would have caught issues before the first run.
