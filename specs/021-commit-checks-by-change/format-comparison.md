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
| `dev_config/git/hooks/pre-commit` | yes | yes | yes (hands over `HEAD^{tree}`) |
| `scripts/check.sh` | yes | yes | yes (kind, guard, run or carry per item) |
| `scripts/check_items.sh` | yes | yes | yes (`changes` field, `consistency` item) |
| `scripts/test.sh` | yes | yes | yes (`--consistency`, `FIN_CHART_FLUTTER`) |
| `scripts/test_check_report.sh` | yes | yes | yes, 123 cases; also the 020 cases moved off the real repository (not predicted, see Verdict) |
| `scripts/test_git_hooks.sh` | yes | yes | yes (parent tree on normal, first, amend and merge commits) |
| `test/consistency/*` (moved) | yes | yes | yes (three tests; `check_items_test` gained `changes`) |
| `README.md`, `CLAUDE.md`, `specs/architecture.md` | yes | yes | yes |
| `.specify/memory/constitution.md` | yes | yes | yes (2.3.0) |
| `specs/README.md` (index) | not named | not named | yes |
| `scripts/verify_pr_checks.sh` | no | not named | yes (V6: the pull request read again before every judgement; found by T033) |
| `.github/workflows/checks.yml` | no (matrix follows the list) | not named | no (the `consistency` job came from the list) |
| GitHub branch protection | yes (research D8) | open item | yes (`local/consistency`, `ci/consistency` on both branches, applied before the first commit) |

Diagrams: the legacy flow diagram shows the whole run-or-carry decision in one picture, which the Spec Kit documents
spread over data-model "Item decision" and the contract; the Spec Kit documents name a test for every rule, which the
legacy test plan lists only by topic.

## Effort

- Both formats were written in the same session; the legacy document is about half the size of the Spec Kit set.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: D1 (SC-001 / SC-002 stated times
  as pass conditions that no test can check without a person) applied to both formats alike; the other findings were
  fixed in the Spec Kit documents and are not recorded separately.
- Implementation: 33 tasks; one full check per phase (about 7 minutes each, integration tests included); one failed
  commit on the `check-report-tests` budget, fixed in the test setup with the owner's choice.

## Measurements (SC-001, SC-002)

Item seconds from `.dev/checks/<tree>.tsv`, summed without `added-checks-time` (computed from two other items). These
are measurements on the owner's machine, not pass conditions; which items run is what the tests check.

| Run | Items run | Item seconds | Hook time |
| --- | --- | --- | --- |
| Last full run on `develop` (tree `7288026b69cd`, 020) | 15 | 388 s | — |
| This branch's code commit `7a21390` (documents and code) | 16 (every item, `consistency` new) | 390 s | 393 s |
| This branch's first documents-only commit `58dc277` | 2 (`consistency`, `language`); 14 carried from tree `4ee2a5a03c8e` | 3 s | 6 s |

SC-001: the documents-only commit took 6 s in the hook instead of about 6.5 minutes; every other item was recorded as
`success` with `skipped: documents only; passed on parent tree 4ee2a5a03c8e…`, the tree of the code commit where it ran.
SC-002: a code commit costs what it did before plus the `consistency` item (3 s); `check-report-tests` fell from 11 s
to 6 s after its 020 cases left the real repository.

## Verdict

- Both formats predicted the same files; neither predicted the one unplanned change: the 020 cases of
  `test_check_report.sh` ran `check.sh` on the real repository, where each `git diff` on the `/mnt/e` mount took 1.8 to
  6.5 s. The first commit failed its 20 s budget at 42 s, and inside the hook those cases also recorded fake results
  under the real committed tree. The legacy Open Items did name the budget as a risk; the Spec Kit research (D9)
  named the rule to stop and ask, which is what happened.
- The Spec Kit set was the more useful during implementation: every contract rule named its test, so the tests of
  T017 and T022 were written straight from the contract, and the guard of research D2 (a wrong hand-over runs
  everything) existed only there. The legacy flow diagram was the quicker way to explain the run-or-carry decision.
- Neither format foresaw the verifier change (`scripts/verify_pr_checks.sh`, contract V6): the first verification of
  pull request #3 failed because the 020 verifier judged a head that turned green while it waited against the merge
  state read before the wait. Only T033, a check against GitHub itself, could find it.
