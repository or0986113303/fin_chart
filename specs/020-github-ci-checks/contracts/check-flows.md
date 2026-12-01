# Contract: Local and GitHub Check Flows

**Feature**: `020-github-ci-checks` | **Date**: 2026-12-01

Every rule below has an automated test (column "Test"). Script tests use fake `flutter`, `gh`, integration scripts and
throwaway git repositories, in the style of `scripts/test_git_hooks.sh`.

## `scripts/check_items.sh`

| # | Rule | Test |
| --- | --- | --- |
| C1 | `--list` prints `name where required log` per item in run order, `session-log` included; `--ci-json` prints a JSON array of the item names with `where ∈ {ci, both}` (never `ci-pr-develop`) | `test/tool/check_items_test.dart` |
| C2 | Names are unique; `required` never names a side the item does not run on (data-model.md "Check item" validation) | same |
| C3 | Every script an item's command names exists | same |
| C4 | `--required develop` prints `local/<name>` for every item with `required ∈ {local, both}` and `ci/<name>` for every item with `required ∈ {ci, both}`; `--required main` leaves out items whose `where` is `ci-pr-develop` | same |

## `scripts/check.sh`

| # | Rule | Test |
| --- | --- | --- |
| K1 | Without options: runs every local item in order, prints the result table (one line per item, as today), exits 0 only when all pass; an item after a failing one still runs except the two integration items (skipped after an earlier failure, shown as `not run`) | `scripts/test_check_report.sh` |
| K2 | `--only <item>`: runs that item alone, same output and log; unknown item → exit 2 | same |
| K3 | After a full run with a clean tree (worktree = index, no untracked unignored file) writes `.dev/checks/<tree>.tsv`; otherwise writes nothing and prints `[check] results not recorded: the working tree differs from the index` | same |
| K4 | `--fix` is passed to the analyzer item as today | same |
| K5 | `added-checks-time` sums only `integration-script-tests` and `git-hook-tests` (budget unchanged); `check-report-tests` fails when it exceeds its own budget `FIN_CHART_CHECK_REPORT_BUDGET` | same |

## `scripts/report_checks.sh`

| # | Rule | Test |
| --- | --- | --- |
| R1 | `<rev>...`: for each commit, posts one status per line of `.dev/checks/<tree of rev>.tsv` (`local/<item>`, state, summary); a commit without a record posts nothing and is listed as `no local results` | `scripts/test_check_report.sh` (fake `gh`) |
| R2 | `--after-push <sha>...`: as R1, after waiting until `gh api repos/<repo>/commits/<sha>` succeeds (every 2 s, at most `FIN_CHART_REPORT_WAIT` = 120 s) | same |
| R3 | `--run <rev>`: requires a clean tree at `<rev>` checked out (else exit 2 with the reason); runs every local item without stopping, records, reports | same |
| R4 | Any `gh` failure: exit 1, `report-latest.status` lists the unsent `sha:item` pairs; never retries silently | same |
| R5 | Descriptions are cut to 140 characters; nothing from `.dev/logs/` but the summary leaves the machine | same |
| R6 | Two reporters at once (two quick pushes): both lines reach `.dev/checks/pushes.tsv` (append under `pushes.lock`), and `report-latest.*` is always a complete file (written to a temporary file and renamed) | same |

## Git hooks (`dev_config/git/hooks/`)

| # | Rule | Test |
| --- | --- | --- |
| H1 | `pre-commit` runs `scripts/check.sh` (every local item, integration included) for every commit, merges included, and cancels the commit when it fails | `scripts/test_git_hooks.sh` |
| H2 | `pre-commit` no longer runs a separate merge-only integration step nor the session-log check | same |
| H3 | `pre-push` starts the reporter detached for the pushed commits not on `origin` and returns 0 at once, even when `gh` is missing or offline | same |
| H4 | `pre-push` prints the previous report's failure (from `report-latest.status`) with the resend command | same |
| H5 | `post-merge`, `post-commit` and `sync_develop.sh` are removed; `scripts/install_dev_config.sh` needs no change (hooks are used in place) | same (no hook moves `develop`) |
| H7 | `pre-commit` computes the tree and the clean-tree check with the environment git gives it (a `git commit -a` records the tree of the temporary index) and runs `scripts/check.sh` with `GIT_INDEX_FILE`, `GIT_DIR`, `GIT_WORK_TREE`, `GIT_PREFIX` and `GIT_REFLOG_ACTION` unset; a `git commit -a` in a throwaway repository whose check creates its own repository passes | `scripts/test_git_hooks.sh` |
| H6 | `check_session_log.sh --base <rev> --head <rev>`: exit 0 when `docs/SESSION_LOG.md` changed between the merge base and the head, else exit 1 naming the file | same |

## `scripts/github_protection.sh`

| # | Rule | Test |
| --- | --- | --- |
| P1 | `--show` (default) prints the protection JSON of `develop` and `main` built from the item list (data-model "Required check set") and the difference to GitHub's current protection | `scripts/test_check_report.sh` (fake `gh`) |
| P2 | `--apply` PUTs both; `enforce_admins: true`, pull requests required with 0 approvals, no force pushes, no deletions | same |
| P3 | `--check` exits 1 and prints the difference when GitHub's protection differs from the planned one, 0 when equal, 3 when GitHub cannot be reached or `gh` is not signed in; it is the command of the `github-settings` item | same |
| P4 | In `scripts/check.sh`, exit 3 of `github-settings` shows `not verified`, does not fail the run, and leaves the item out of the record (no line, so GitHub shows it missing) | same |

## `scripts/verify_pr_checks.sh` (research D14)

| # | Rule | Test |
| --- | --- | --- |
| V1 | For the branch's open pull request, checks every pushed head (from `.dev/checks/pushes.tsv`) whose `ci/*` checks completed; waits for the newest head's `ci/*` (every 30 s, at most `FIN_CHART_VERIFY_WAIT` = 20 minutes); heads not verified stay `verified: no` and are taken up by the next run, including the one `session_start.sh` starts | `scripts/test_check_report.sh` (fake `gh` with recorded answers) |
| V2 | Fails a head when a required context is missing (SC-004), when push → last `ci/*` completion exceeds 15 minutes (SC-001), or push → last `local/*` status exceeds 60 s (SC-006) | `test/tool/verify_checks_test.dart` (the judgement in `tool/verify_checks.dart`) |
| V3 | Fails a head when `mergeStateStatus` is `BLOCKED` while every required context is `success`, or not `BLOCKED` while one is missing, pending or failing (SC-005); records `not protected` and skips this rule when the base branch has no protection; judged only for the pull request's current head and not for a draft (`n/a`) | `test/tool/verify_checks_test.dart` |
| V4 | Writes `.dev/logs/verify-latest.{log,status}`; started detached by the reporter after posting; a `gh` failure is logged, never blocks anything; `session_start.sh` shows a failed verification | same, and `scripts/test_git_hooks.sh` for the detached start |
| V5 | One verifier at a time: a second one started while `.dev/checks/verify.lock` is held exits 0 at once without writing; the running one verifies every head still `verified: no`, including heads added after it started | same |

## `scripts/publish_audit.sh`

| # | Rule | Test |
| --- | --- | --- |
| A1 | Scans every blob reachable from any ref and every author / committer; prints rule, path, commit, first 4 characters only | `scripts/test_check_report.sh` (planted repository) |
| A2 | Exit 1 when a secret rule matches or an author / committer address is not a GitHub noreply address, 0 otherwise | same |
| A3 | `--repo <path or URL>` audits a fresh mirror clone (every ref the server has, pull request refs included) | same (a local bare repository with a `refs/pull/1/head` ref) |
| A4 | The public repository: a mirror of every ref has 0 findings (SC-007) | `scripts/publish_audit.sh --repo <public URL>` after publishing (D13 step 7), output kept in `docs/history-rewrite.md` |

## `.github/workflows/checks.yml`

| # | Rule | Test |
| --- | --- | --- |
| W1 | Triggers: `push` (all branches), `pull_request` into `develop` and `main`; concurrency per ref with cancel in progress | `test/tool/check_items_test.dart` (reads the file as text) |
| W2 | The matrix comes from `scripts/check_items.sh --ci-json`; each job is named `ci/${{ matrix.item }}` and runs `scripts/check.sh --only` | same |
| W3 | `ci/integration-web` is a matrix job with its Chrome setup step; `ci/session-log` is the only job of `.github/workflows/session-log.yml`, triggered by pull requests into `develop` only (a job skipped on push would count as passed) | same |
| W4 | `permissions: contents: read`; no `secrets.` reference; every `uses:` is an `actions/*` action pinned to a 40-character SHA | same |
| W5 | Flutter comes from `dev_config/flutter-version` | same |
| W6 | On GitHub, a pushed commit shows every `ci/*` check and, with a local record, every `local/*` check; a pull request lacking one cannot be merged | V1–V5 after every push, P3 on every commit (research D14) |
| W7 | Workflow jobs that create git repositories set a git identity first (`git config --global user.name/user.email` with a fixed non-personal value) | `test/tool/check_items_test.dart` |

## Documents

| # | Rule | Test |
| --- | --- | --- |
| D1 | README has a check table with one row per item (name, local / GitHub, required, log); rows = `check_items.sh --list` | `test/tool/check_items_test.dart` |
| D2 | README's layout names every new script (`readme_test.dart` R9 already) | `test/tool/readme_test.dart` |
