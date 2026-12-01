# Research: Separate GitHub and Local Test Flows with Checks GitHub Can Confirm

**Feature**: `020-github-ci-checks` | **Date**: 2026-12-01 | **Spec**: [spec.md](spec.md)

Facts gathered on 2026-12-01 from the repository and from GitHub (`gh api`):

- `origin` is private; `GET repos/<owner>/fin_chart/branches/develop/protection` answers HTTP 403 "Upgrade to
  GitHub Pro or make this repository public to enable this feature".
- No `.github/` folder exists. Local Flutter: 3.50.0 stable (framework revision `ab2912035e`).
- `scripts/check.sh` runs nine steps (analyzer, tests, language check, tests of the language check, emulator script
  tests, device script tests, integration script tests, git hook tests, the 20 s budget of the last two) in about
  4 minutes; `scripts/integration_test.sh` takes 129–149 s (emulator running) for both platforms.
- The web run of `scripts/integration_test.sh` needs Chrome, a chromedriver of the same major version and a Chrome
  policy file under `/etc/opt/chrome/policies/managed` (notifications for `http://localhost:*`).
- All 150 commits carry the author `mir` with the owner's personal e-mail address.

## D1. Where each check runs (one item list)

**Decision**: one versioned item list, `scripts/check_items.sh`, names every check item with its command, its log, and
where it runs (`local`, `ci` or `both`) and whether GitHub requires it. Everything else derives from it:
`scripts/check.sh` runs the local items, the GitHub workflow builds its job matrix from it (`--ci-json`), the reporter
reports the local items, and the protection script builds the required set. A Dart test (`test/tool/check_items_test.dart`)
holds README's check table, the workflow file and the list together.

| Item | Local (pre-commit) | GitHub | Required on GitHub |
| --- | --- | --- | --- |
| `analyze` | yes | yes | `local/analyze`, `ci/analyze` |
| `test` (all but timing tests) | yes (with `test-timing`, as today) | yes | both |
| `test-timing` (`*_perf_test.dart`) | yes | yes | `local/test-timing` only (D6) |
| `language` | yes | yes | both |
| `language-check-tests` | yes | yes | both |
| `emulator-script-tests` | yes | yes | both |
| `device-script-tests` | yes | yes | both |
| `integration-script-tests` | yes | yes | both |
| `git-hook-tests` | yes | yes | both |
| `check-report-tests` (new, D4) | yes | yes | both |
| `added-checks-time` | yes | no (budget of the owner's machine) | `local/added-checks-time` |
| `flutter-version` (new, D3) | yes | yes | both |
| `integration-device` | yes | no (emulator) | `local/integration-device` |
| `integration-web` | yes | no (D7: after the trial, owner decision) | `local/integration-web` |
| `session-log` | no | pull requests into `develop` (own job, not in the matrix) | `ci/session-log` on `develop` (D9) |
| `github-settings` (new, D14; listed once protection is applied) | yes | no (needs the owner's admin sign-in) | `local/github-settings` |

Every item, `session-log` included, is a line of `scripts/check_items.sh`; `session-log` has `where: ci-pr-develop`,
which `--ci-json` leaves out of the matrix (its job needs the pull request's base) and the protection script requires
on `develop` only.

`test` and `test-timing` are split into two items (today `scripts/test.sh` already runs the timing tests separately,
after the others); locally both run as before, so nothing local changes but the report granularity.

**Rationale**: FR-002 (one set of rules), FR-006 (one list; a new step is reported and required without a second edit),
FR-009 (required set in one place). A bash list keeps the scripts the source of truth, needs no package and can be read
by the workflow and by Dart tests alike.

**Alternatives considered**: a YAML or JSON file read by the scripts (needs a parser in bash or a package); job names
written out in the workflow (a second list that drifts; the matrix is generated instead).

## D2. GitHub workflow shape

**Decision**: `.github/workflows/checks.yml`, triggered by `push` (every branch) and `pull_request` (into `develop`
and `main`), with `concurrency: <workflow>-<ref>` and `cancel-in-progress: true` (spec US1 scenario 5). Jobs:

1. `items`: checks out, prints the CI items as JSON (`scripts/check_items.sh --ci-json`) as a job output.
2. `check` (matrix over the items, `fail-fast: false`, job `name: ci/${{ matrix.item }}`): installs the pinned Flutter
   (D3), runs `scripts/check.sh --only <item>`, prints the same failure summary as locally, uploads `.dev/logs/` as an
   artifact (FR-003).
3. (Until T056; the web integration tests then moved to the local flow.) `integration-web` (`name: ci/integration-web`): Flutter, the runner's Chrome and chromedriver, the policy file
   written with `sudo`, `scripts/integration_test.sh --web-only`, logs uploaded.
4. `session-log` (`name: ci/session-log`) in its own workflow `.github/workflows/session-log.yml`, triggered only by
   pull requests into `develop`: `check_session_log.sh --base <base sha> --head <head sha>`. (Changed during
   implementation: inside `checks.yml` the job would be skipped on every push, and GitHub counts a skipped required
   check as passed, so a push run could hide a failing pull-request run of the same commit.)

Until T056, `ci/integration-web` was a matrix job like the others; a step limited to that item writes the Chrome policy and
points `FIN_CHART_CHROMEDRIVER` at the runner's chromedriver.

Only GitHub's own actions are used (`actions/checkout`, `actions/cache`, `actions/upload-artifact`), pinned by commit
SHA; no secret is read; `permissions: contents: read`.

**Rationale**: one job per item gives one check per item (SC-003); the matrix comes from D1; first-party actions only
(Constitution IV spirit; the reason is recorded here). Duplicate runs for a pull request branch (push and
pull_request) are accepted: a public repository has no minute limit on standard runners, and both carry the same
names, which is what branch protection reads.

**Alternatives considered**: `subosito/flutter-action` (third-party; D3 does the same with `git clone`); one job running
`scripts/check.sh` (one check for everything: against SC-003); only `pull_request` triggers (spec FR-001 asks for every
push).

## D3. Flutter version pin

**Decision**: `dev_config/flutter-version` holds `3.50.0`. The workflow clones `https://github.com/flutter/flutter.git`
at that tag (`--depth 1`), caches it with `actions/cache` keyed by the version, runs `flutter --version` and
`flutter precache --web`, and puts its `bin` on `PATH` through `$GITHUB_PATH`. The new item `flutter-version` (local and
CI) compares `flutter --version --machine`'s `frameworkVersion` with the file and fails naming both.
(Changed after the first run: the plan had a job-wide `FIN_CHART_FLUTTER_HOME` read by `scripts/_env.sh`; the 006 hook
tests hide dart by replacing `PATH`, and the inherited variable put it back, so `ci/test` failed on GitHub only.)

**Rationale**: FR-004; a local upgrade without updating the file turns `local/flutter-version` red, so the bump is
deliberate and CI follows it.

**Alternatives considered**: `pubspec.yaml` `environment: flutter:` (a lower bound, not a pin); a third-party action
reading `.fvmrc`.

## D4. Local results and reporting them on push

**Decision**:

- **Recording** (`pre-commit`): the hook runs every local item in list order through `scripts/check.sh` (which now
  also runs the integration items, FR-015). As today every item of the full check runs even after a failing one; the
  two integration items are skipped after an earlier failure (`not run`; the commit is cancelled anyway, and they cost
  minutes and the emulator). When the working tree equals the
  index (`git diff --quiet` and no untracked, not ignored file), the results are written to
  `.dev/checks/<tree>.tsv` (`item<TAB>state<TAB>summary<TAB>time`), where `<tree>` is `git write-tree`. Otherwise
  nothing is recorded and the hook says why and how to report later (FR-007). The commit itself proceeds or is
  cancelled exactly as the checks decide.
- **The index git hands the hook**: `git commit -a` / `git commit <paths>` run `pre-commit` with `GIT_INDEX_FILE`
  pointing at a temporary index. The hook computes `<tree>` and the clean-tree comparison with that environment
  (it is the content being committed), then runs `scripts/check.sh` with git's repository variables unset
  (`GIT_INDEX_FILE`, `GIT_DIR`, `GIT_WORK_TREE`, `GIT_PREFIX`, `GIT_REFLOG_ACTION`), as `test_git_hooks.sh` already does
  for its own cases. Found on 2026-12-01: a `git commit -a` failed `assertion_report_test`, `lock_report_test` and case
  64 of `test_integration_test.sh` (exit 128 in their throwaway repositories).
- **Key by tree, not commit**: the commit SHA does not exist yet in `pre-commit`; the tree does, and a commit with the
  same tree has the same content. So an amended message, or a rebase or cherry-pick that reproduces a checked tree,
  keeps valid results; a new tree has none (spec edge case).
- **Reporting** (`pre-push`): GitHub's status API answers 422 for a commit it does not have yet, and git has no
  post-push hook. The new `pre-push` hook reads the pushed refs from stdin, lists the pushed commits not yet on
  `origin` (`git rev-list <local> --not --remotes=origin`, at most 50, plus each pushed tip) and starts
  `scripts/report_checks.sh --after-push <sha>...` detached (`setsid nohup`), logging to
  `.dev/logs/report-latest.log`. The reporter waits until each commit is visible on GitHub (poll every 2 s, up to
  120 s), then posts one commit status per recorded item: context `local/<item>`, state `success` / `failure`,
  description = summary (≤ 140 characters). A tree without results posts nothing, so GitHub shows the required local
  checks as "Expected" and the pull request stays blocked.
- **Failures** (FR-008): the push is never blocked; the reporter writes `report-latest.status`; the next `pre-push`
  and the SessionStart summary print a failed or unsent report with the command to resend:
  `scripts/report_checks.sh <rev>` (posts the recorded results of `<rev>`) or `scripts/report_checks.sh --run <rev>`
  (with a clean working tree at `<rev>`: runs every local item without stopping at the first failure, records,
  reports; the way to give a rebased commit its results and the only source of failing local reports).
- `gh` is the only GitHub client (already installed and the credential helper); `FIN_CHART_GH` replaces it in tests.

**Rationale**: SC-006 (no command besides `git push`, visible within a minute), FR-007 (tree binding), FR-008.

**Alternatives considered**: posting in `pre-push` synchronously (the commit is not on GitHub yet: 422); git notes
pushed with the branch and turned into statuses by a workflow with `GITHUB_TOKEN` (more moving parts, and a workflow
would be posting "local" results); a `scripts/push.sh` wrapper (the owner asked for plain `git push`).

## D5. Branch protection

**Decision**: `scripts/github_protection.sh` (`--show` default, `--apply`) builds the protection of `develop` and
`main` from D1 and applies it with `gh api -X PUT repos/<repo>/branches/<b>/protection`:

- `required_status_checks.contexts` = every required item of D1 (`local/*`, `ci/*`; `ci/session-log` for `develop`
  only);
- `required_status_checks.strict` = `true` for `develop` (the head must contain `develop`, so the checks of the head
  cover exactly what the merge produces); `false` for `main` (D8);
- `required_pull_request_reviews` with `required_approving_review_count: 0` (changes only through pull requests, no
  second reviewer exists); `enforce_admins: true` (the owner cannot bypass); `allow_force_pushes: false`,
  `allow_deletions: false`; `restrictions: null`.

`--show` prints the JSON and the difference to what GitHub has; `--check` prints the difference and exits 1 when there
is one (the `github-settings` item, D14); tests run all three modes against a fake `gh`.

**Rationale**: FR-009, SC-005; `enforce_admins` keeps Constitution III's "no bypass" on GitHub too.

**Alternatives considered**: repository rulesets (same effect; the classic protection API is simpler to show and
diff); setting it by hand in the web UI (not versioned, not testable).

## D6. Timing tests on hosted runners

**Decision**: the timing tests keep their budgets and stay required through `local/test-timing` (run on the owner's
machine, where the budgets were measured, as today). On GitHub they run as `ci/test-timing`, shown but **not
required**, so a slow or noisy runner cannot block a merge, and their numbers stay visible. Approved by the owner on 2026-12-01;
owner approval was requested
at the design confirmation (Constitution III: no budget is loosened; a check that never ran on GitHub is not
weakened by adding it as information).

**Alternatives considered**: required on GitHub (blocks merges on runner noise; pressure to loosen budgets); not run on
GitHub (loses the information); larger budgets on CI (a weakened check).

## D7. Web integration tests on GitHub

**Decision** (for the trial; see the outcome below): `ci/integration-web` runs `scripts/integration_test.sh --web-only` on `ubuntu-latest` (Chrome and a
matching chromedriver are preinstalled; the workflow writes the policy file with `sudo` and points
`FIN_CHART_CHROMEDRIVER` at the runner's chromedriver). It starts **not required**. The first runs of the
implementation are the trial: the result per group is recorded in this file (Trial section, filled during
implementation) and the owner decides whether it becomes required, as the spec states (approach approved by the owner on 2026-12-01). A service that refuses the
runner's region answers 403 or 451; the integration summary marks such group failures "regional refusal (HTTP <code>)"
from the status code of the `MarketDataException` in the failing case's output (whether every source group prints it
today is checked during implementation; where it does not, the case's failure message gains the status code).

Risk known before the trial: Bybit refuses requests from the United States, where hosted runners usually are; the
`bybit` group may then fail every time on GitHub. Its local result stays required (`local/integration-web`).

Found in the first run (2026-12-01): in a browser the refusal is not visible as HTTP 403. CloudFront's block page has
no CORS header, so the fetch fails as a network error ("Failed to fetch") and the 403 / 451 marking cannot see it;
the marking still covers the device run and any service whose refusal carries CORS headers.

**Outcome of the trial (T056, owner decision 2026-12-01)**: the web integration tests left GitHub (`where: local`): the
`bybit` group failed on every run because the service refuses the runners' region, Coinbase hit public rate limits
shared with other users of the runners, and the notification test failed intermittently in the runner's Chrome. Kept
as a required local check (`local/integration-web`); the workflow has no Chrome step any more.

**Rationale**: FR-013, US1 scenario 6.

**Alternatives considered**: a self-hosted runner in the owner's region (runs pull request code on the owner's machine
in a public repository; rejected in the spec); skipping the `bybit` group on CI (a skipped test, Constitution III).

## D8. Merge flow, `develop` following `main`

**Decision**:

- Feature branch → `develop`: bring the branch up to date with `develop` (`git merge develop` on the branch; the
  pre-commit hook runs every local item for the merge commit), push, then merge the pull request on GitHub
  (`gh pr merge --merge`), as `strict` requires.
- `develop` → `main`: a pull request from `develop`; `main` only ever receives merges of `develop`, so the tree of the
  merge equals `develop`'s head tree, which carries the local reports; `strict: false` on `main` avoids having to
  merge `main` back into `develop` first.
- "`develop` follows `main`" (`sync_develop.sh` with `post-merge` / `post-commit`) is removed: it pushed `develop` to
  the merge commit of `main` directly, which protection refuses, and with merges made on GitHub it never runs.
  `develop` and `main` then differ by `main`'s merge commits only, whose trees equal earlier `develop` trees.
- After a merge on GitHub the owner updates locally with `git pull` on `develop` / `main` (the pre-commit hook does not
  run for a fast-forward).

**Rationale**: FR-014; nothing bypasses protection; the local checks of the merged content are the head's.

**Alternatives considered**: keep local merges and push them (refused by protection; the merge commit has no reports);
`strict: true` on `main` (every release would need a `main` → `develop` pull request first, each adding a merge
commit); "Rebase and merge" (rewrites commits, new trees may lack results).

## D9. Session-log requirement

**Decision**: `check_session_log.sh` gains `--base <rev> --head <rev>`: the pull request's branch must have changed
`docs/SESSION_LOG.md` since its merge base with the base branch. The workflow runs it as `ci/session-log` for pull
requests into `develop`; it is required there. The local merge-time call in `pre-commit` is removed with local merges.

**Rationale**: FR-014 (the handoff note stays required, now visible on GitHub); `develop` → `main` pull requests are
not feature branches and have no note of their own, as today.

## D10. Pre-commit runs everything; the merge-only step goes

**Decision**: `pre-commit` runs `scripts/check.sh`, which now includes `integration-device` and `integration-web`
(each `scripts/integration_test.sh --device-only` / `--web-only`, so each platform has its own result and budget).
The "merge into `develop` / `main` runs the integration tests" branch of `pre-commit` and its tests are replaced by
"every commit runs them". `pre-merge-commit` keeps calling `pre-commit` (merging `develop` into a branch is a commit
too). `scripts/check.sh` keeps its flags for development use: `--only <item>` (one item, used by CI), `--list`.
`scripts/check.sh` without options and the hook run the same thing, so "run `scripts/check.sh` after every change"
in CLAUDE.md now includes the integration tests.

**Rationale**: FR-015 (owner decision 2026-12-01); every local commit has results for every local item.

**Consequence accepted by the owner**: a commit takes the full check plus both integration runs (about 4 + 2.5
minutes today, more when the emulator must boot) and needs the emulator, Chrome and the real services.

**Time budget of the added script tests**: `added-checks-time` keeps its 20 s budget over the integration-script and
git-hook tests (13–14 s today). The new `check-report-tests` item gets its own budget instead of joining that sum
(`FIN_CHART_CHECK_REPORT_BUDGET`, 20 s, measured inside the item), so 014's budget is neither loosened nor pushed over
by unrelated tests. If a budget is exceeded during implementation, the work stops and the owner is asked; no budget is
raised without their approval (Constitution III).

## D11. Audit before making the repository public

**Decision**: `scripts/publish_audit.sh` scans every blob reachable from any ref (`git rev-list --objects --all`) and
every commit's author and committer for: private key headers, GitHub / AWS / Slack / OpenAI style tokens, `password=`
/ `secret=` / `api_key=` assignments with a literal value, files named `.env`, `*.jks`, `*.keystore`,
`key.properties`, `google-services.json`, and every author / committer address that is not a GitHub noreply address
(`*@users.noreply.github.com`). It prints findings (path or commit, rule; never a secret value, only its first 4
characters) and exits 1 when anything matched, 0 otherwise. `--repo <path or URL>` audits another repository (a fresh
`--mirror` clone, so every ref the server has, pull request refs included, is scanned). Tests use a throwaway
repository with planted findings. It runs twice: on the rewritten mirror before publishing (D13), and on a mirror clone
of the public repository afterwards (SC-007).

**Alternatives considered**: `gitleaks` / `trufflehog` (third-party binaries; the patterns needed here are few).

## D13. Publishing: rewritten history in a new public repository

**Decision** (owner choice A, 2026-12-01):

1. Push every local branch not yet on `origin` (this feature's branch) to the old private repository, so the rewrite
   covers all work.
2. Make a fresh `git clone --mirror` of the old repository under `.dev/publish/` (not `/tmp`, CLAUDE.md).
3. Rewrite it with `git filter-repo --mailmap <file>`: the owner's personal address → `<id>+<login>@users.noreply.github.com`
   for author and committer, names unchanged (`<id>` from `gh api user`; the address is not sent anywhere but GitHub,
   which already knows it). `git filter-repo` also rewrites abbreviated SHAs inside commit messages; it writes
   `filter-repo/commit-map` (old → new).
4. Drop `refs/pull/*` from the mirror (GitHub-owned refs; they cannot be pushed and must not carry old objects).
5. Run `scripts/publish_audit.sh` on the mirror; findings go to the owner; stop on any.
6. Owner confirms. Rename the old repository (`gh repo rename fin_chart-archive`, stays private), create the new public
   `fin_chart` (`gh repo create --public`, default branch `develop`), push `develop`, `main` and the feature branch.
7. Run `scripts/publish_audit.sh --repo <new URL>` (a mirror of what GitHub serves): 0 findings (SC-007).
8. Local repository: `origin` → new URL, `git fetch`, reset each local branch to its rewritten counterpart (the
   working tree is clean; `.dev/` is untouched), `git config user.email <noreply>`; the owner turns on "Block command
   line pushes that expose my email" in GitHub settings.
9. `docs/history-rewrite.md`: why and when, and a table old SHA → new SHA for every SHA cited in `docs/` and `specs/`
   (found by a scan of 7–40 hex characters that resolve in the commit map). Documents keep the old SHAs as written.

`git filter-repo` is a development tool, not an app dependency (Constitution IV concerns packages; the reason is
recorded here anyway): the git project recommends it over `filter-branch`, which is slow and error-prone. It is
installed with `uv tool install git-filter-repo` (uv is already used for Spec Kit), named by the task with the
owner's approval; nothing else uses it afterwards.

**Rationale**: FR-016, SC-007: GitHub keeps pull request refs forever (`refs/pull/1/head` exists), so a force push to
the same repository would leave the old commits fetchable; a new repository has no such refs.

**Alternatives considered**: rewrite in place and ask GitHub Support to purge (slow, not guaranteed); an orphan commit
without history (owner chose to keep the history); `git filter-branch --env-filter` (deprecated by git for this use).

## D12. Constitution and documents

**Decision**: amend the constitution (`/speckit-constitution`, owner approval) from 2.1.0 to 2.2.0 (MINOR: the
integration-test rule changes where and when it runs): Principle II and Development Workflow say the integration tests
run in the pre-commit hook for every commit, their results and the full check are reported to GitHub per item, and
`develop` / `main` accept changes only through pull requests whose required checks are green. Principle II also gains
one sentence for development tooling: scripts that call external tools or services (GitHub, the Android SDK) are
covered by script tests with fake tools plus automated verification of the real service where one exists (D14),
as the emulator and device scripts already are. CLAUDE.md ("Common
Commands", "Git Branches", "Development Workflow", architecture lines for the new scripts and `.github/`), README (the
two flows with the check table of FR-011; layout entries for every new script, as `readme_test.dart` R9 requires),
`specs/architecture.md` (principle row "Automated verification only", the tooling component diagram, a Decision Log
entry).

Preview of the audit on the private repository's whole history (2026-12-01, before the rewrite): one finding, the
owner's personal address as author or committer (322 times); no key, token, password or sensitive file name in any
blob of any ref.

Audit of the rewritten mirror (T042): one finding, the fake password the audit test planted as a literal in
`scripts/test_check_report.sh` (commit `198f65d`); the token and key were already put together at run time, the password
was missed. With the owner's decision the test builds it at run time too, and the rewrite replaces that line in history
with the fixed form (`git filter-repo --replace-text`); only that file of that commit changes.

## D14. Verifying the GitHub side without a person (Constitution II)

**Decision**: the behaviour that only GitHub shows is checked by scripts that run on their own, in addition to the
fake-`gh` tests of each script:

- **`github-settings` item** (local, required): `scripts/github_protection.sh --check` compares GitHub's protection of
  `develop` and `main` with the planned one; any difference fails the commit (SC-005: direct pushes refused, pull
  requests required, the required contexts, `enforce_admins`). Added to the item list in the task that applies the
  protection, so it never fails before protection exists. When GitHub cannot be reached or `gh` is not signed in, the
  item is `not verified` (owner decision 2026-12-01, option 2 of the second analysis): the commit proceeds, the result
  table says so, and the record of the tree gets no line for it, so `local/github-settings` is missing on GitHub and
  the pull request stays blocked until `scripts/report_checks.sh --run` checks it again. Nothing is treated as passed.
- **`scripts/verify_pr_checks.sh`**, started detached by the reporter after it has posted (so after every push): for
  the branch's open pull request, every pushed head whose `ci/*` checks have completed is checked for; the newest head
  is waited for (poll every 30 s, at most 20 minutes) so the head that is finally merged is verified too, and
  `session_start.sh` runs it again for heads still unverified (a closed terminal, a timeout); the checks are
  (a) every required context present (SC-004),
  (b) the time from the push to the last `ci/*` completion ≤ 15 minutes (SC-001, GitHub's check-run timestamps against
  the push time the reporter recorded),
  (c) the time from the push to the last `local/*` status ≤ 1 minute (SC-006, status `created_at`),
  (d) `mergeStateStatus` is `BLOCKED` exactly when a required context is missing, pending or failing (SC-005); on a
  branch without protection (before it is applied) (d) is recorded `not protected` and skipped, the other checks still
  apply, and `github-settings` is what requires the protection to exist.
  Results go to `.dev/logs/verify-latest.{log,status}`; `session_start.sh` shows a failure. Concurrency: one verifier
  at a time (`flock` on `.dev/checks/verify.lock`; a second one exits at once, the running one takes up every head
  still unverified); the reporter appends to `.dev/checks/pushes.tsv` under `.dev/checks/pushes.lock`, and two
  reporters write `report-latest.*` through a temporary file renamed into place, so neither file is ever half written. Its rules are tested with a
  fake `gh` answering recorded GitHub responses.
- **SC-002, SC-003 by construction**: the workflow runs `scripts/check.sh --only <item>` and nothing else per item
  (W2, Dart test) and `--only` runs exactly one item (K2, script test); together they prove that a shared check runs the
  same command on both sides and that a broken item reddens only its own check. The one-off trial on GitHub (a
  deliberately broken item per kind) supplements these tests.

**Rationale**: Constitution II requires every success criterion to be verified without a person; the trials of the
first draft (push and look) were manual.

**Alternatives considered**: a CI job reading protection with `GITHUB_TOKEN` (the token cannot read branch protection);
a scheduled workflow (needs a stored admin token: a secret, against FR-005); running the verification inside `pre-push`
before the push (the new head has no results yet; earlier heads are checked instead, and the newest after its
checks finish).

## Trial (filled during implementation)

| Run | Commit | `ci/integration-web` groups failing | Cause | Owner decision |
| --- | --- | --- | --- | --- |
| [46587012426](https://github.com/or0986113303/fin_chart/actions/runs/46587012426) (push), 46587012591 (pull request) | `e388859` | `bybit` REST: spot and perpetual catalog, candles, day opens, and its negative control (7 of 11; the WebSocket cases pass); `notifier-web`: "a shown notification is listed by the service worker" (no active service worker) | Bybit refuses the runner's region, seen by the browser as "Failed to fetch"; the service worker is not active yet in the runner's headless Chrome (passes locally) | runs locally only (owner decision 2026-12-01, T056) |

| [46589759443](https://github.com/or0986113303/fin_chart/actions/runs/46589759443) (push) and the pull request run | `623d6ab` | `bybit` REST as before (7); `coinbase` "spot candles of BTC-USD on all five intervals": HTTP 429 "Public rate limit"; `notifier-web` passed this time | the region refusal is stable; the notifier failure is intermittent on the runner; hosted runners share IP addresses, so public rate limits are hit by others' traffic | runs locally only (owner decision 2026-12-01, T056) |

Other results of the first run, recorded for SC-002 / FR-012:

| Check | Result | Cause | Action |
| --- | --- | --- | --- |
| `ci/test` | 1 failure: `reply_language_test` "the pre-tool hook exits 0 without dart (006)" | the job-wide `FIN_CHART_FLUTTER_HOME` put dart back on the test's `PATH` (D3) | workflow uses `$GITHUB_PATH`; `_env.sh` change removed |
| `ci/test-timing` (not required, D6) | `watchlist_icons_perf_test` "ready icons": live updates 416 581 µs over the 401 187 µs budget (+14 %) | slower runner, as D6 expected | none; budgets unchanged, `local/test-timing` stays required |
| `ci/session-log` | failure | the branch has no handoff note yet (T059) | expected |
| the other 9 items | passed on both runs | | |

Second run (`623d6ab`): every required `ci/*` check passed on both runs (`ci/test` included after the fix);
`ci/test-timing` failed on another budget (2 434 µs per built row against 1 000 µs), confirming that the runner's
timing varies too much to require it (D6).

SC-003 supplementary trial (T022, owner decision 2026-12-01): no throwaway branch was pushed. The first run is the
evidence: a real failure in one item (`ci/test`) turned only that check red while the nine other items passed on both
runs. The other kinds (analyzer, language, script tests) are covered by the automated tests K2 (`--only` runs exactly
one item) and W2 (each job runs only `scripts/check.sh --only <item>`).

Phase 4 end to end (T033, T034), commit `4a813f1` on 2026-12-01:

| Step | Result |
| --- | --- |
| pre-commit | 14 items passed (both integration platforms); the record of the tree written |
| first commit attempt | cancelled: `FIN_CHART_RECORD_TREE` reached the `check.sh` runs inside `check-report-tests` (6 cases); fixed, case 6a |
| first push | refused by GitHub: "push declined due to email privacy restrictions" (the owner had turned on the setting of research D13 step 8); the repository's `user.email` became the noreply address and the commit was amended with `--reset-author` |
| report | 14 `local/*` statuses posted 17 s after the push, none unsent |
| verification | `4a813f1 pass, missing -, ci 6 min, local 16 s, not protected` (V3 skipped until protection, F2); the amended-away `1bdf844` skipped as not part of the pull request |

Supplementary trials on the public repository (T047), 2026-12-01:

| Trial | Result |
| --- | --- |
| a direct push of an empty commit to `develop` | refused: "GH006: Protected branch update failed ... Changes must be made through a pull request. 26 of 26 required status checks are expected."; `develop` unchanged |
| the pull request with `ci/session-log` failing and checks running | `mergeStateStatus` BLOCKED |
| verification of `0100aa7` and `31a569f` | both pass (ci 6 / 4 min, local 15 / 18 s); V3 `n/a (draft)`: GitHub does not judge a draft, so V3 waits for the pull request to be ready |
| a refused push's reporter | appended its head to `pushes.tsv`, so the verifier took a commit GitHub never had for the newest head and stopped waiting for `0100aa7`; the reporter now records a head only once GitHub has it (case 51a) |
| `ci/git-hook-tests` on the first push of `0100aa7` | failed (cases 29, 30): `pre-push` was `100644` in git (`core.fileMode false` on the owner's mount), so no fresh clone would run it; fixed, case 33 added |
