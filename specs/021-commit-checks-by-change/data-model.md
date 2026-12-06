# Data Model: Commit Checks Chosen by the Kind of Change

Extends the 020 data model (`specs/020-github-ci-checks/data-model.md`: "Check item", "Local result record"). No app data
changes; everything here is development tooling.

## Change kind

Derived for one hook run from the parent tree P and the committed tree T (research D1).

| Value | Condition on the paths of `git diff-tree -r --name-only --no-renames P T` |
| --- | --- |
| `documents` | at least one path, every path ends in `.md` |
| `code` | at least one path, none ends in `.md` |
| `both` | at least one path of each kind |
| `none` | no path (for example a message-only amend) |
| (no kind) | P missing (first commit) or unreadable, T not a tree id, or the working tree differs from T: every item runs |

Validation: the suffix test is case-sensitive (`.MD`, `.markdown` are code); a path with a mode or symlink change counts by
its path.

## Check item (changed)

One new field; the others are those of 020.

| Field | Values | Rule |
| --- | --- | --- |
| `changes` | `documents` \| `code` \| `both` | the kinds of change the item checks; required for every item |

Line format of `scripts/check_items.sh` (and of a `FIN_CHART_CHECK_ITEMS` file):
`name|where|required|changes|output|log|command`. `--list` prints
`name<TAB>where<TAB>required<TAB>changes<TAB>log<TAB>output<TAB>command`.

Items after this feature (order of the run; `where` / `required` as in 020 unless stated):

| Item | where | required | changes |
| --- | --- | --- | --- |
| `analyze` | both | both | code |
| `test` (no longer runs `test/consistency/`) | both | both | code |
| `test-timing` | both | local | code |
| `consistency` (new: `bash scripts/test.sh --consistency`) | both | both | both |
| `language` (unchanged command) | both | both | both |
| `language-check-tests` | both | both | code |
| `emulator-script-tests` | both | both | code |
| `device-script-tests` | both | both | code |
| `integration-script-tests` | both | both | code |
| `git-hook-tests` | both | both | code |
| `check-report-tests` | both | both | code |
| `added-checks-time` | local | local | code |
| `flutter-version` | both | both | code |
| `github-settings` | local | local | code |
| `integration-device` | local | local | code |
| `integration-web` | local | local | code |
| `session-log` | ci-pr-develop | ci | documents (never run locally) |

No current local item has `changes` = documents, so a code-only commit runs every item; the value exists for a future
item. `session-log` keeps running only on GitHub; its `changes` value only documents what it reads.

## Item decision (per hook run)

For each local item, in order:

1. No kind (see Change kind) → **run**.
2. The kinds the commit changed (`documents` → {documents}, `code` → {code}, `both` → {documents, code}, `none` → {})
   share at least one kind with the kinds the item checks (`documents` → {documents}, `code` → {code}, `both` →
   {documents, code}) → **run**.
3. The parent tree's record has no line for the item, or its state is not `success` → **run**.
4. `added-checks-time`, and one of its parts runs in this run → **run** (research D7).
5. Otherwise → **carry**.

## Local result record (unchanged format)

`.dev/checks/<tree>.tsv`, one line per item: `item<TAB>state<TAB>summary<TAB>time` (020). A carried line:

| Field | Value |
| --- | --- |
| state | `success` |
| summary | `skipped: documents only; passed on parent tree <origin>` (or `code only`, `no changes`) |
| time | the time of this run (UTC, ISO 8601) |

`<origin>` is the full id of the tree on which the item last ran: P when P's line is a run result, otherwise the tree
named in P's carried summary.

## Hand-over from the hook to `scripts/check.sh`

| Variable | Value | Unset by `check.sh` before items run |
| --- | --- | --- |
| `FIN_CHART_RECORD_TREE` | committed tree id, or `none:<reason>` (020) | yes |
| `FIN_CHART_PARENT_TREE` | `HEAD^{tree}` id, or empty for a first commit | yes |
