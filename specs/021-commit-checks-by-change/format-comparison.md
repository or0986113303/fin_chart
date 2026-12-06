# Format Comparison: Commit Checks Chosen by the Kind of Change

- Feature: `specs/021-commit-checks-by-change/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/commit-checks.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the "Implementation Scope" actual column and
> the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| `.md` = document, else code (FR-001) | found, with case and rename rules | found; case rule only in tests | Spec Kit more precise |
| Hook-only classification, manual runs full (FR-002, D5) | found | found | same |
| Carry only a recorded parent success (FR-004) | found | found (flow) | same |
| Carried line names the tree that really ran (FR-005, D3) | found | found | same |
| Language check kept whole, run on every commit (FR-006) | found (after the owner's question; first planned as two items) | found (written as two items, then corrected) | both first split it; the owner's question showed the split saved under a second |
| Consistency item for every kind (FR-007, FR-008) | found | found | same |
| GitHub full runs (FR-009) | found | found | same |
| No skip switch (FR-010, B3) | found, plus "a wrong hand-over runs everything" | found as a requirement only | Spec Kit adds the working-tree check (research D2) |
| Constitution amendment (FR-011) | found | found | same |
| Timing (SC-001, SC-002) | which items run (tested); 2 min and about 60 s more as recorded measurements (after `/speckit-analyze` D1) | 2 min; "not noticeably slower" | both first stated times as pass conditions, which Constitution II cannot test without a person |
| `added-checks-time` recomputed when a part runs | found (research D7) | missing | Spec Kit found it |
| Protection order (apply before the list commit) | found (research D8), reasoned from `github-settings` | listed as an open item | Spec Kit decided it |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Overall approach | carry by kind | carry by kind (Option A of three) | no | legacy compared test-impact and pre-push options, Spec Kit only local alternatives |
| Where the kind is computed | `check.sh` from two handed trees | `check.sh` from two handed trees | no | |
| Trusting the hand-over | verified against the working tree | not discussed | yes | Spec Kit closed a hole |
| Language item | one item, `changes` = both (research D4) | one item, run on every commit | no | neither format measured the check's time before proposing the split |
| Consistency membership | folder `test/consistency/` | folder `test/consistency/` | no | |
| Carried state | `success` with a `skipped:` summary | same | no | |

Alternatives considered: Spec Kit: 2–3 per decision in research.md (D1–D10) vs Legacy: 3 whole-design options.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `dev_config/git/hooks/pre-commit` | yes | yes | |
| `scripts/check.sh` | yes | yes | |
| `scripts/check_items.sh` | yes | yes | |
| `scripts/test.sh` | yes | yes | |
| `scripts/test_check_report.sh` | yes | yes | |
| `scripts/test_git_hooks.sh` | yes | yes | |
| `test/consistency/*` (moved) | yes | yes | |
| `README.md`, `CLAUDE.md`, `specs/architecture.md` | yes | yes | |
| `.specify/memory/constitution.md` | yes | yes | |
| `.github/workflows/checks.yml` | no (matrix follows the list) | not named | |

Diagrams: the legacy flow diagram shows the whole run-or-carry decision in one picture, which the Spec Kit documents
spread over data-model "Item decision" and the contract; the Spec Kit documents name a test for every rule, which the
legacy test plan lists only by topic.

## Effort

- Both formats were written in the same session; the legacy document is about half the size of the Spec Kit set.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: (after `/speckit-analyze`)

## Verdict

(after implementation)
