# Contract: Local and GitHub Check Flows

**Feature**: `020-github-ci-checks` | **Date**: 2026-12-01

Every rule below has an automated test (column "Test"). Script tests use fake `flutter`, `gh`, integration scripts and
throwaway git repositories, in the style of `scripts/test_git_hooks.sh`.

## `scripts/check_items.sh`

| # | Rule | Test |
| --- | --- | --- |
| C1 | `--list` prints `name where required log` per item in run order; `--ci-json` prints a JSON array of the item names with `where ∈ {ci, both}` | `test/tool/check_items_test.dart` |
| C2 | Names are unique; `required` never names a side the item does not run on | same |
| C3 | Every script an item's command names exists | same |

## `scripts/check.sh`

| # | Rule | Test |
| --- | --- | --- |
| K1 | Without options: runs every local item in order, prints the result table (one line per item, as today), exits 0 only when all pass; an item after a failing one still runs except the two integration items (skipped after an earlier failure, shown as `not run`) | `scripts/test_check_report.sh` |
| K2 | `--only <item>`: runs that item alone, same output and log; unknown item → exit 2 | same |
| K3 | After a full run with a clean tree (worktree = index, no untracked unignored file) writes `.dev/checks/<tree>.tsv`; otherwise writes nothing and prints `[check] results not recorded: the working tree differs from the index` | same |
| K4 | `--fix` is passed to the analyzer item as today | same |

## `scripts/report_checks.sh`

| # | Rule | Test |
| --- | --- | --- |
| R1 | `<rev>...`: for each commit, posts one status per line of `.dev/checks/<tree of rev>.tsv` (`local/<item>`, state, summary); a commit without a record posts nothing and is listed as `no local results` | `scripts/test_check_report.sh` (fake `gh`) |
| R2 | `--after-push <sha>...`: as R1, after waiting until `gh api repos/<repo>/commits/<sha>` succeeds (every 2 s, at most `FIN_CHART_REPORT_WAIT` = 120 s) | same |
| R3 | `--run <rev>`: requires a clean tree at `<rev>` checked out (else exit 2 with the reason); runs every local item without stopping, records, reports | same |
| R4 | Any `gh` failure: exit 1, `report-latest.status` lists the unsent `sha:item` pairs; never retries silently | same |
| R5 | Descriptions are cut to 140 characters; nothing from `.dev/logs/` but the summary leaves the machine | same |

## Git hooks (`dev_config/git/hooks/`)

| # | Rule | Test |
| --- | --- | --- |
| H1 | `pre-commit` runs `scripts/check.sh` (every local item, integration included) for every commit, merges included, and cancels the commit when it fails | `scripts/test_git_hooks.sh` |
| H2 | `pre-commit` no longer runs a separate merge-only integration step nor the session-log check | same |
| H3 | `pre-push` starts the reporter detached for the pushed commits not on `origin` and returns 0 at once, even when `gh` is missing or offline | same |
| H4 | `pre-push` prints the previous report's failure (from `report-latest.status`) with the resend command | same |
| H5 | `post-merge`, `post-commit` and `sync_develop.sh` are removed; `scripts/install_dev_config.sh` needs no change (hooks are used in place) | same (no hook moves `develop`) |
| H6 | `check_session_log.sh --base <rev> --head <rev>`: exit 0 when `docs/SESSION_LOG.md` changed between the merge base and the head, else exit 1 naming the file | same |

## `scripts/github_protection.sh`

| # | Rule | Test |
| --- | --- | --- |
| P1 | `--show` (default) prints the protection JSON of `develop` and `main` built from the item list (data-model "Required check set") and the difference to GitHub's current protection | `scripts/test_check_report.sh` (fake `gh`) |
| P2 | `--apply` PUTs both; `enforce_admins: true`, pull requests required with 0 approvals, no force pushes, no deletions | same |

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
| W3 | Jobs `ci/integration-web` and `ci/session-log` (pull requests into `develop`) exist | same |
| W4 | `permissions: contents: read`; no `secrets.` reference; every `uses:` is an `actions/*` action pinned to a 40-character SHA | same |
| W5 | Flutter comes from `dev_config/flutter-version` | same |
| W6 | On GitHub, a pushed commit shows every `ci/*` check and, with a local record, every `local/*` check; a pull request lacking one cannot be merged | the repository's own pull requests after `--apply` (every merge exercises it; recorded in quickstart) |

## Documents

| # | Rule | Test |
| --- | --- | --- |
| D1 | README has a check table with one row per item (name, local / GitHub, required, log); rows = `check_items.sh --list` plus `session-log` | `test/tool/check_items_test.dart` |
| D2 | README's layout names every new script (`readme_test.dart` R9 already) | `test/tool/readme_test.dart` |
