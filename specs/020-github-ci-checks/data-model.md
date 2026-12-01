# Data Model: Separate GitHub and Local Test Flows with Checks GitHub Can Confirm

**Feature**: `020-github-ci-checks` | **Date**: 2026-12-01

No app data changes: nothing in `lib/`, `SharedPreferences` or the integration manifest. The entities below live in
scripts, `.dev/` and on GitHub.

## Check item (`scripts/check_items.sh`)

One line per item, in the order `scripts/check.sh` runs them:

| Field | Values | Rule |
| --- | --- | --- |
| `name` | kebab-case, unique | becomes `local/<name>` and `ci/<name>` |
| `where` | `local`, `ci`, `both`, `ci-pr-develop` | `local` / `both` items run in `scripts/check.sh` and the hook; `ci` / `both` in the workflow matrix; `ci-pr-develop` only in its own job for pull requests into `develop` (never in `--ci-json`) |
| `required` | `local`, `ci`, `both`, `none` | which of `local/<name>` / `ci/<name>` branch protection requires |
| `command` | a command run from the project root | `scripts/check.sh --only <name>` runs exactly this |
| `log` | file name under `.dev/logs/` | the full output; printed on failure, uploaded by CI |
| `output` | `stream`, `tee`, `capture` | `stream`: the command prints and writes `log` itself (`analyze.sh`, `test.sh`, `check_language.sh`); `tee`: printed and saved to `log` by `check.sh` (the two integration platforms, which would otherwise share `integration-latest.log`); `capture`: saved to `log` only and printed on failure (the script tests, as today) |

Items of 020 (research D1): `analyze`, `test`, `test-timing`, `language`, `language-check-tests`,
`emulator-script-tests`, `device-script-tests`, `integration-script-tests`, `git-hook-tests`, `check-report-tests`
(own budget `FIN_CHART_CHECK_REPORT_BUDGET`, default 20 s, research D10), `added-checks-time` (derived: the time of
`integration-script-tests` and `git-hook-tests`, budget `FIN_CHART_ADDED_CHECKS_BUDGET`, default 20 s, unchanged),
`flutter-version`, `integration-device`, `integration-web` (`where: local` after the trial, T056), `session-log` (`where: ci-pr-develop`, `required: ci`),
and, once protection is applied, `github-settings` (`where: local`, `required: local`, research D14). Validation: names
unique; `required` never names a side the item does not run on (`required: ci` needs `where: ci|both|ci-pr-develop`,
`required: local` needs `where: local|both`).

## Local result record (`.dev/checks/<tree>.tsv`)

Written by `scripts/check.sh` when it runs every item (the hook, `report_checks.sh --run`) and the working tree equals
the index.

| Field | Meaning |
| --- | --- |
| file name `<tree>` | `git write-tree` of the index the results belong to |
| `item` | check item name |
| `state` | `success` or `failure` (an item not reached after an earlier failure has no line; `github-settings` marked `not verified` because GitHub was unreachable has no line either) |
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

| Field | Value |
| --- | --- |
| `contexts` (`develop`) | every `local/<item>` with `required ∈ {local, both}` and every `ci/<item>` with `required ∈ {ci, both}`, `ci/session-log` included |
| `contexts` (`main`) | the same without items whose `where` is `ci-pr-develop` |
| `strict` | `true` on `develop`, `false` on `main` |
| `enforce_admins` | `true` |
| pull requests | required, 0 approvals; no force pushes, no deletions |

## Verification record (`.dev/logs/verify-latest.{log,status}`, research D14)

| Field | Meaning |
| --- | --- |
| `sha` | a pushed head of the branch's pull request |
| `missing` | required contexts absent on it (SC-004) |
| `ci_minutes` | push → last `ci/*` completion; fails above 15 (SC-001) |
| `local_seconds` | push → last `local/*` status; fails above 60 (SC-006) |
| `blocked_ok` | GitHub's `mergeStateStatus` is `BLOCKED` exactly when a required context is not `success` (SC-005); `not protected` when the base branch has no protection |
| `verified` | `yes` once all checks above ran for the head; heads with `no` are verified again by the next run (newest head after its `ci/*` finish, or at session start) |

The push time per pushed head is written by the reporter (`.dev/checks/pushes.tsv`: `sha<TAB>push time`, appended
under the lock `.dev/checks/pushes.lock`). One verifier runs at a time (`.dev/checks/verify.lock`); a verifier started
while another holds the lock exits at once, since the running one takes up every head still `verified: no`.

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
