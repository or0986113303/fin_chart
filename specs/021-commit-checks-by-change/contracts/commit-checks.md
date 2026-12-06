# Contract: Commit Checks Chosen by the Kind of Change

Extends `specs/020-github-ci-checks/contracts/check-flows.md`; rules not named here (K, H, R, V, C, W, P) are unchanged.
Each rule names the test that covers it.

## Classification (B)

- **B1** A path is a document exactly when it ends in `.md`; every other path is code. The kind is `documents`, `code`,
  `both` or `none` from the paths changed between the handed parent tree and the handed committed tree, renames counted
  on both sides. *Test*: `test_check_report.sh` (one case per kind, a rename `.md` → `.txt`, `README.MD`).
- **B2** There is no kind, and every item runs, when the committed tree is not handed over or is `none:<reason>`, the
  parent tree is empty or unreadable, the working tree has untracked files, or the working tree differs from the committed
  tree. *Test*: `test_check_report.sh` (first commit, `none:`, a wrong handed tree, an untracked file).
- **B3** No option, variable or file selects a kind or skips an item; the only inputs are the two trees, the working tree
  and the recorded results. *Test*: `test_check_report.sh` (`--help`/usage lists no such option; a parent tree handed for
  content that differs runs everything).

## Item decision (D)

- **D1** An item runs when the kind is `both`, or the kind is one of its `changes`, or its parent record line is missing
  or not `success`; otherwise it is carried. *Test*: `test_check_report.sh`.
- **D2** `added-checks-time` runs again when one of its parts runs. *Test*: `test_check_report.sh`.
- **D3** A carried item writes `item, success, "skipped: <kind text>; passed on parent tree <origin>", now` to the record
  of the committed tree, where `<origin>` is the tree on which the item last ran; the result table shows it as skipped with
  the short tree id. *Test*: `test_check_report.sh` (carried twice in a row names the first tree).
- **D4** Items that run behave as in 020 (order, logs, "not run" for integration items after a failure, budgets); a
  carried item is never a failure. *Test*: existing `test_check_report.sh` cases.
- **D5** `scripts/check.sh` without the hand-over (any manual run, `--only`, `scripts/report_checks.sh --run`, the GitHub
  workflow) runs every selected item. *Test*: `test_check_report.sh`.

## Hook (H8)

- **H8** The pre-commit hook (and pre-merge-commit through it) hands over `FIN_CHART_PARENT_TREE` = `HEAD^{tree}`, empty
  when `HEAD` does not resolve; `check.sh` unsets it before items run, like `FIN_CHART_RECORD_TREE` (020 H7).
  *Test*: `test_git_hooks.sh` (normal commit, first commit, merge, amend; an item never sees the variable).

## Verifier (V6)

- **V6** `scripts/verify_pr_checks.sh` reads the open pull request again before every judgement, so the merge state
  it compares with the required checks is GitHub's state at that moment, not the one read before waiting for the
  checks (extends 020 V1-V5; found by T033 on pull request #3). *Test*: `test_check_report.sh` case 119.

## Item list (L)

- **L1** Every item has `changes` ∈ {documents, code, both}; `--list` prints it as the fourth column.
  *Test*: `test/consistency/check_items_test.dart`, `test_check_report.sh` case 28.
- **L2** The items are those of `data-model.md` "Check item"; `consistency` runs on both sides and is required on both;
  `language` and `consistency` have `changes` = both, every other local item code. *Test*: `check_items_test.dart`.
- **L3** README's check table has a column for the kinds of change and matches `--list`. *Test*: `check_items_test.dart`.

## Consistency tests (T)

- **T1** `scripts/test.sh --consistency` runs exactly the test files under `test/consistency/` and writes
  `consistency-latest.log`; `--no-timing` runs every other non-timing test; the plain run runs all. `FIN_CHART_FLUTTER`
  (tests only) replaces the `flutter` command, as in `scripts/check_flutter_version.sh`. *Test*: `test_check_report.sh`
  (a fake flutter records the files each mode passes), `test/consistency/readme_test.dart` (the script options exist)
  and `check_items_test.dart` (the item command).

## Protection (P4)

- **P4** The planned protection is `--required` of the new list; GitHub is changed with `scripts/github_protection.sh
  --apply` only after the owner approves, before the commit that changes the list (research D8). *Test*:
  `check_items_test.dart` (planned contexts), the `github-settings` item (GitHub matches the plan).
