# Format Comparison: Bug fix: the dev setup re-adds forced merge commits on develop and main

- Feature: `specs/031-fix-no-ff-merge-option/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/install-git-settings.md`,
  `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the "Implementation Scope" actual column
> and the Verdict are filled in after implementation. A bug fix keeps both short.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Stop writing the setting (FR-001) | found (D1, G2) | found | same |
| Remove an existing setting (FR-002) | found (D2: `--get-all` then `--unset-all`, `set -e`) | found | Spec Kit names the exit-status trap of `--unset` |
| Fast-forward-only pulls (FR-003) | found (D3, G4) | found | same |
| Printed summary and header (FR-004) | found (G5) | found (impact list) | same |
| Hooks unchanged, explicit merges still checked (FR-005) | found (G9) | found (flow) | same |
| Script tests (FR-006) | found (D4, G1-G9) | found (test plan) | same cases |
| Documents (FR-007) | found (D5) | found | Spec Kit also records why README does not change |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Fix the cause or the habit | change the setup (D1) | option B | no | |
| Second guard | `pull.ff only` (D3; `pull.rebase` rejected) | `pull.ff only` | no | legacy rejected fetch + reset instead (option C) |
| Test place | existing `test_git_hooks.sh`, real script (D4) | the same | no | |

Alternatives considered: Spec Kit: 2 per decision (D1, D3, D4) vs Legacy: 3 whole-fix options.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `scripts/install_dev_config.sh` | yes | yes | yes (git block, header, two summary lines) |
| `scripts/test_git_hooks.sh` | yes | yes | yes (cases 34-57) |
| CLAUDE.md | yes | yes | yes ("Git Branches": `git pull --ff-only`; "Automatic checks": what the script sets) |
| `specs/architecture.md` (Decision Log) | yes | no | yes |
| README | no (D5) | no | no |

Diagrams: the legacy flow diagram shows the pull decision (fast-forward or refused) and the unchanged work-branch merge
in one picture; the Spec Kit contract states the same as G7-G9.

## Effort

- Both written in the same sitting, the legacy document after the plan (as in 030, not an independent prediction).
- `/speckit-analyze` findings, first round: D1 (critical: FR-007 and the header part of FR-004 had no automated test),
  C1 (`core.hooksPath` not cited by its implementing task), E1 (outside-repository edge case untested), L1 (a missing
  `rsync` must fail visibly). The legacy document's test plan missed D1 and E1 as well; neither format planned a test
  for documents.

## Verdict

- Which document predicted the implementation better, and why: Spec Kit, narrowly. Both named the same two files and
  CLAUDE.md; only Spec Kit predicted the architecture Decision Log entry, and its research D2 named the trap that the
  tests then found in the old script: a key written twice makes `git config` without `--unset-all` / `--get-all` fail,
  so the old script stopped under `set -e` on such a repository (case 42 failed before the fix).
- What the other format caught that this one missed: nothing new; its flow diagram states G7-G9 in one picture.
  Neither format planned tests for documents until the first analysis (D1).
- Recommendation: keep both; for bug fixes of tooling the legacy document adds little beyond the options table, which is
  allowed to stay short (as here).
