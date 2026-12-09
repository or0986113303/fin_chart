# Research: Commit Checks Chosen by the Kind of Change

All decisions build on the 020 check flow (`specs/020-github-ci-checks/`: research D1 item list, D4 results recorded by
tree, contract K1–K5 / H1–H7 / C1–C4). Nothing here needs a new package or a network service.

## D1. How a commit's kind is computed

- **Decision**: `scripts/check.sh` computes it from two trees handed over by the pre-commit hook: the tree being committed
  (`FIN_CHART_RECORD_TREE`, as today) and the new `FIN_CHART_PARENT_TREE` (`git rev-parse -q --verify HEAD^{tree}` in the
  hook; empty for a first commit). The changed paths are `git diff-tree -r --name-only --no-renames <parent> <tree>`; a
  path ending in `.md` is a document, every other path code. Result: `documents`, `code`, `both` or `none`.
- **Rationale**: the trees are exact content, so the kind is a fact about what is committed, not about the working tree;
  `--no-renames` lists both sides of a rename, so renaming `a.md` to `a.txt` counts as code (spec edge case). During a
  merge or an amend, `HEAD` is the first parent or the amended commit, whose tree has the comparable results.
- **Alternatives considered**: classifying in the hook and handing over a kind (a kind variable would be a skip switch,
  FR-010); `git diff --cached --name-only` (wrong with `git commit -a`, which uses a temporary index the check never sees,
  020 contract H7).

## D2. Carrying is safe even though the trees are handed over

- **Decision**: `check.sh` carries results only when (a) both trees are handed over, the committed one being a tree id and
  not `none:<reason>`, (b) the working tree has no untracked files and matches the handed tree (`git diff --quiet <tree>`),
  and (c) the parent tree's record has a `success` line for the item. Anything else runs the item. A run without the
  hand-over (any manual run, `--only`, `scripts/report_checks.sh --run`, GitHub) never carries.
- **Rationale**: the hand-over is not a switch: setting the variables by hand can only carry a result of exactly the
  content being checked, which is what the hook does (FR-010). Check (b) makes a wrong hand-over harmless.
- **Alternatives considered**: trusting the variables like `FIN_CHART_RECORD_TREE` today (a wrong value would carry
  results of other content); detecting "running inside a hook" (git sets no reliable marker, and the hook already runs
  `check.sh` without git's variables, 020 H7).

## D3. Which kinds each item checks

- **Decision**: a new field `changes` in the item list: `documents`, `code` or `both`. `language` and `consistency` →
  both; every other local item → code. No current item has `documents`; the value stays for a future item and is
  covered by the script tests with fake items. An item runs when the commit's kind includes one of its kinds
  (`both` commits run everything; `none` commits run nothing new), or when it has no carried result (D2).
- **Rationale**: the rule lives in the single item list (020 D1), so the README table and the tests can follow it; a new
  item states its kinds once.
- **Alternatives considered**: a hard-coded list in `check.sh` (a second source of truth); deriving kinds from item names.

## D4. The language check stays one item (owner decision, 2026-12-02)

- **Decision**: `language` keeps its command, rules, exclusions and log, with `changes` = both, so it runs for every kind
  of commit. `scripts/check_language.sh` does not change.
- **Rationale**: one item has one result, so a documents-only commit could only run it whole or carry it whole, and
  carrying would leave the changed `.md` files unchecked. The whole check takes about 0.7 s (measured on 2026-12-02), so
  running it whole costs nothing; the required contexts keep `local/language` and `ci/language`.
- **Alternatives considered**: splitting it into `language-documents` and `language-code` (the first plan: two
  `--documents` / `--code` modes, two items, `language` removed from the required contexts; rejected by the owner because
  it saves under a second for a larger change).

## D5. The consistency item

- **Decision**: move `readme_test.dart`, `check_items_test.dart` and `integration_manifest_test.dart` from `test/tool/` to
  `test/consistency/`; `scripts/test.sh --consistency` runs that folder (log `consistency-latest.log`); `--no-timing` leaves
  it out; the plain `scripts/test.sh` still runs everything. New item `consistency` (where both, required both, changes
  both), placed right after `test-timing`.
- **Rationale**: a folder states membership without a list to maintain, and a future test that compares documents with
  code goes there. The files keep their depth, so the relative import `../../integration_test/src/manifest.dart` is
  unchanged. Each file runs exactly once in a full run (FR-007).
- **Alternatives considered**: a file list in `test.sh` (a second list); a `consistency` tag (`flutter test --tags` needs
  `dart_test.yaml` and every test to stay tagged).

## D6. The carried record line

- **Decision**: `<item>\tsuccess\tskipped: <documents only|code only|no changes>; passed on parent tree <tree>\t<now>`,
  where `<tree>` is the tree on which the item really ran: the parent tree, or the tree already named by the parent's own
  carried line. The table printed by `check.sh` shows `<item>: skipped (<kind>; passed on parent tree <12 chars>)`.
- **Rationale**: the record format and the reporter stay unchanged (FR-005), so GitHub receives `success` with this summary
  as the status description (≤ 140 characters: 87 at most); naming the original tree keeps the chain traceable.
- **Alternatives considered**: a new state `skipped` (the reporter, the verifier and GitHub's required checks would need a
  new rule, contradicting the spec).

## D7. `added-checks-time` and the integration items

- **Decision**: `added-checks-time` is a code item; when it would be carried but one of its two parts
  (`integration-script-tests`, `git-hook-tests`) runs in this commit, it is computed again. The rule "integration items
  are not run after an earlier failure" stays; a carried item never counts as a failure.
- **Rationale**: the budget is a statement about the parts' times; a stale sum next to a fresh part would be misleading.
- **Alternatives considered**: always running it (it would sum zeros for carried parts and pass vacuously).

## D8. Order of the branch protection change

- **Decision**: the protection planned by `scripts/check_items.sh --required` changes in the same commit as the item list
  (adds `local/consistency` and `ci/consistency`; nothing is removed). Because `github-settings` fails while GitHub
  differs from the plan, `scripts/github_protection.sh --apply` runs, after the owner approves, right before that commit;
  the commit's own pre-commit run then passes `github-settings`.
- **Rationale**: the head of this branch reports `consistency` from that commit on, so requiring it early blocks nothing
  on this branch; an open pull request whose head lacks the item would wait for it, so the absence of other open pull
  requests is checked before applying.
- **Alternatives considered**: applying after the merge (every commit of the branch from the list change on would fail
  `github-settings` locally and could not be made); committing with a failing `github-settings` (the hook cancels it, and
  bypassing it is forbidden).

## D9. Where the new behaviour is tested

- **Decision**: new cases in `scripts/test_check_report.sh` (throwaway repositories with `FIN_CHART_CHECK_ITEMS` fake
  items that print and record their runs): every kind, missing / failed / carried parent results, the carried summary, a
  first commit, a wrong hand-over, a manual run, `added-checks-time` recomputed; `scripts/test_git_hooks.sh` gets the hook
  hand-over of the parent tree (first commit, merge, amend). `check_items_test.dart` checks the `changes` field and the
  README table column; a "021 test modes" section of `scripts/test_check_report.sh` runs a copy of `scripts/test.sh` with a
  fake flutter (`FIN_CHART_FLUTTER`) and checks the files each mode passes (`--consistency`, `--no-timing`, plain).
- **Rationale**: Constitution II (script tests with fake tools); the existing harnesses already build such repositories.
- **Alternatives considered**: a new script-test item (another required context, and the 20 s budget of
  `check-report-tests` is measured per item: if the new cases push it over, the owner decides whether to raise the budget
  or split the script, Constitution III).

## D10. Cost of a full run

- **Decision**: the consistency item adds one `flutter test` start (about 20–40 s on the 9p mount). SC-001 and SC-002
  state their pass conditions as which items run (tested automatically, Constitution II); the times (under 2 minutes, at
  most about 60 s more) are expected effects, measured from the recorded item durations and recorded, not pass
  conditions.
- **Rationale**: a time on the owner's machine cannot be an automated test that runs without a person on any machine;
  which items run decides the time and can be tested; a percentage of a run dominated by the integration tests would vary
  with the emulator anyway.
- **Alternatives considered**: running the consistency tests inside the test item and splitting only the record (the
  test item would then have to run on documents-only commits).
