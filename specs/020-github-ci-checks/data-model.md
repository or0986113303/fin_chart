# Data Model: Separate GitHub and Local Test Flows with Checks GitHub Can Confirm

**Feature**: `020-github-ci-checks` | **Date**: 2026-12-01

No app data changes: nothing in `lib/`, `SharedPreferences` or the integration manifest. The entities below live in
scripts, `.dev/` and on GitHub.

## Check item (`scripts/check_items.sh`)

One line per item, in the order `scripts/check.sh` runs them:

| Field | Values | Rule |
| --- | --- | --- |
| `name` | kebab-case, unique | becomes `local/<name>` and `ci/<name>` |
| `where` | `local`, `ci`, `both` | `local` items run in `scripts/check.sh` and the hook; `ci` / `both` in the workflow matrix |
| `required` | `local`, `ci`, `both`, `none` | which of `local/<name>` / `ci/<name>` branch protection requires |
| `command` | a command run from the project root | `scripts/check.sh --only <name>` runs exactly this |
| `log` | path under `.dev/logs/` | the full output; printed on failure, uploaded by CI |

Items of 020 (research D1): `analyze`, `test`, `test-timing`, `language`, `language-check-tests`,
`emulator-script-tests`, `device-script-tests`, `integration-script-tests`, `git-hook-tests`, `check-report-tests`,
`added-checks-time` (derived: the time of the two items before it plus `check-report-tests`, budget
`FIN_CHART_ADDED_CHECKS_BUDGET`, default 20 s), `flutter-version`, `integration-device`, `integration-web`; plus the
CI-only `session-log` (develop pull requests). Validation: names unique; `required` never names a side the item does
not run on (`required: ci` needs `where: ci|both`).

## Local result record (`.dev/checks/<tree>.tsv`)

Written by `scripts/check.sh` when it runs every item (the hook, `report_checks.sh --run`) and the working tree equals
the index.

| Field | Meaning |
| --- | --- |
| file name `<tree>` | `git write-tree` of the index the results belong to |
| `item` | check item name |
| `state` | `success` or `failure` (an item not reached after an earlier failure has no line) |
| `summary` | one line, ≤ 140 characters: counts and duration (`412 tests, 3m40s`; `0 issues`; `web: 47 passed, 61s`) |
| `time` | ISO 8601 UTC end time |

Lifecycle: created or replaced whenever the same tree is checked again; the 200 newest files are kept. A record is
never moved to another tree.

## Local check report (GitHub commit status)

Posted by `scripts/report_checks.sh` for each line of the record of the commit's tree:

| GitHub field | Value |
| --- | --- |
| `sha` | the pushed commit (its tree = record file name) |
| `context` | `local/<item>` |
| `state` | `success` / `failure` |
| `description` | the record's summary |
| `target_url` | none (local logs are not public) |

Report state of the last run: `.dev/logs/report-latest.log` and `report-latest.status` (`exit=`, `time=`, `unsent=`
list of `sha:item`).

## Required check set (derived, `scripts/github_protection.sh`)

`develop`: every `local/<item>` with `required ∈ {local, both}`, every `ci/<item>` with `required ∈ {ci, both}`, and
`ci/session-log`. `main`: the same without `ci/session-log`. `strict`: `true` on `develop`, `false` on `main`.

## Flutter version pin (`dev_config/flutter-version`)

One line, a Flutter release tag (`3.50.0`). Read by the workflow and the `flutter-version` item.

## State transitions of a commit's checks on GitHub

```text
pushed ──► ci/* pending ──► ci/* success | failure
   │
   └─(pre-push reporter, tree has a record)──► local/* success | failure
   └─(no record)──► local/* "Expected" (missing) ──(report_checks.sh --run <rev>)──► local/* success | failure
pull request mergeable ⇔ every required context of the head is success
```
