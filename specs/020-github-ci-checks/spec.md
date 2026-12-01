# Feature Specification: Separate GitHub and Local Test Flows with Checks GitHub Can Confirm

**Feature Branch**: `020-github-ci-checks`

**Created**: 2026-12-01

**Status**: Implemented

**Input**: User description: "unit tests and integration tests: separate the test workflow on GitHub from the local
test flow, and submit check items so that the GitHub side can confirm them" (given in Traditional Chinese).

## Background

Since 2026-11-30 the repository has a private GitHub remote (`origin`, default branch `develop`). The owner's merge
flow, agreed on 2026-11-30, is: open a pull request on GitHub for review, merge locally so that the git hooks run,
then push; GitHub marks the pull request merged. The first pull request (#1, `019`) was merged this way.

Today every check is local:

- `scripts/check.sh` (analyzer, unit and widget tests, language check, tests of the scripts and git hooks; about
  4 minutes) runs in the pre-commit hook before every commit;
- `scripts/integration_test.sh` (Android emulator and headless Chrome against the real market, on-chain and icon
  services; about 2.5 minutes) runs in the merge hook before every merge into `develop` and `main`.

GitHub knows nothing about these results. A pull request shows no checks, so a reviewer on GitHub cannot tell whether
the branch passed anything, and a commit pushed from a machine without the hooks installed (or a change made on GitHub
itself) is never checked. There is no `.github/` folder.

Facts that bound the design:

- The repository is private on the free plan: GitHub refuses branch protection and required status checks
  ("Upgrade to GitHub Pro or make this repository public", HTTP 403). The owner chose to make it public (2026-12-01),
  which enables both; public repositories also have no minute allowance on standard hosted runners.
- Branch protection with required checks applies to every way into the protected branch: a merge commit made locally
  and pushed has no checks of its own, so the "merge locally, then push" flow of 2026-11-30 cannot stay as it is.
- The integration tests need an Android emulator (hardware acceleration), a browser and the real external services;
  some of those services restrict access by region, and the hosted runners' region differs from the owner's.

## Clarifications

### Session 2026-12-01

- Q: Which local results are reported to GitHub, and when? → A: automatically when a branch is pushed: for each
  pushed commit, the local checks that passed or failed on exactly that commit's content (the full check of the
  pre-commit hook, the integration tests) are reported (User Story 2).
- Q: GitHub cannot require checks on a private repository on the free plan; how is the merge requirement enforced?
  → A: make the GitHub repository public and let GitHub require the checks: a pull request into `develop` or `main`
  cannot be merged without a fully passing local test report (User Story 3).
- Q: Do the integration tests also run on GitHub? → A: the web part does (headless Chrome on GitHub, its own check);
  the Android emulator part stays local (User Story 1, FR-013).
- Q: With merges made on GitHub, the local merge hook no longer runs; where do the local integration tests run? → A:
  the local check flow moves to every commit: the pre-commit hook runs the full check and the integration tests
  (emulator and headless Chrome) for every commit, so every commit made locally has its local results to report
  (FR-015).
- Q: Every commit carries the owner's personal e-mail address, and GitHub keeps pull request refs (`refs/pull/1/head`)
  that a history rewrite cannot remove; how is the address kept out of the public repository? → A: rewrite the whole
  history with the author and committer set to the owner's GitHub noreply address and publish it as a **new** public
  repository (no old pull request refs); the current private repository is kept as an archive until the owner decides;
  future commits use the noreply address (FR-010, FR-016).
- Q: The protection comparison needs GitHub on every commit; what happens when GitHub is unreachable? → A: the item is
  marked "not verified": the commit proceeds, but that item has no recorded result, so the pull request shows it
  missing and stays blocked until it is checked again (FR-014, FR-017).
- Q: After the trial runs, does the web integration check stay on GitHub? → A: no; a market service refuses the hosted
  runners' region on every run, so the web integration tests run only locally (`local/integration-web`, required);
  FR-013 changed accordingly (owner decision 2026-12-01, T056).
- Q: Are the local results reported as two grouped checks (full check, integration tests) or item by item? → A: item
  by item: every step of the full check and each integration platform is its own local check, and all of them are
  required (FR-006, FR-009).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - GitHub runs the automated checks on every pushed change and shows the result (Priority: P1)

The owner pushes a branch or opens a pull request. Without any action on their part, GitHub runs the checks that need
no device and no personal setup (analyzer, unit and widget tests, language check, tests of the scripts and hooks) on a
clean machine and shows each one as a named check with pass or fail on the commit and on the pull request. A failing
check links to its output.

**Why this priority**: it is the core of the request; it also catches what the local hooks miss (a machine without the
hooks, an edit made on GitHub, a file that exists only in the owner's working tree).

**Independent Test**: verified automatically: the workflow runs exactly the single-item command per check and that
command runs exactly one item, so a broken item reddens only its own check. Supplementary demonstration: push a branch
with a deliberately failing unit test: only the unit-test check fails; fix it and push: it turns green.

**Acceptance Scenarios**:

1. **Given** a branch is pushed to GitHub, **When** the push arrives, **Then** GitHub starts the automated checks for
   its newest commit and shows each as a separately named check.
2. **Given** a pull request into `develop` or `main` is open, **When** its branch receives a new commit, **Then** the
   checks run again for that commit and the pull request shows their results.
3. **Given** a check fails, **When** the owner opens it, **Then** they see the same failure summary the local scripts
   print (failing test names, analyzer issues, language findings with file and line).
4. **Given** the checks on GitHub and `scripts/check.sh` locally run on the same commit, **When** both finish, **Then**
   they reach the same verdict (the GitHub flow runs the same scripts, not a second copy of the rules).
5. **Given** two commits are pushed in quick succession to one branch, **When** the second arrives, **Then** the
   checks still running for the first may be cancelled, and the result shown is for the newest commit.
6. **Given** a branch is pushed, **When** the GitHub flow runs, **Then** no GitHub check depends on a real market
   service (the web integration tests ran on GitHub during the trial and were moved to the local flow, FR-013).

---

### User Story 2 - Local-only checks are reported to GitHub as checks (Priority: P1)

The checks the owner's machine runs for every commit (each step of the full check, and the integration tests on the
emulator and in the browser) report their results to GitHub for the commit they ran on, one check per item (owner
decision 2026-12-01), so the pull request shows each of them next to the GitHub checks with a clear name that says it
ran locally, and a failure points at the exact item. Reporting happens
automatically when a branch is pushed (owner decision 2026-12-01): every local result recorded for a pushed commit's
exact content is sent; a commit with no local run gets no local check, so the pull request shows it as missing and the
owner runs the missing check (for example the integration tests) and pushes again, or resends the report.

**Why this priority**: the request asks for "check items that the GitHub side can confirm"; without it the integration
tests, which run only locally, remain invisible on GitHub.

**Independent Test**: run the integration tests on a branch, push it: the pull request shows a local integration check
for that exact commit; change a file and commit again without running them: the new commit shows no local
integration check (a result never carries over to another commit).

**Acceptance Scenarios**:

1. **Given** the local integration tests passed on commit C, **When** C's result is reported, **Then** GitHub shows a
   passing check named for the local integration tests on C, with its time and summary (cases, duration).
2. **Given** the local run failed, **When** it is reported, **Then** GitHub shows a failing check on that commit.
3. **Given** the pre-commit hook passed the full check and the integration tests for commit C (FR-015) and C is
   pushed, **When** the push runs, **Then** the pull request shows every local check item passing on C, one check
   per item, without any extra command.
4. **Given** one item of a local run failed (for example the language check) while the others passed, **When** the
   results are reported, **Then** only that item's local check is red and its summary names the failure; the other
   items are green.
5. **Given** the working tree had uncommitted changes when the local check ran, **When** results are reported,
   **Then** no result is reported for a commit whose content differs from what was checked.
6. **Given** GitHub cannot be reached or the owner is not signed in, **When** a report is attempted, **Then** the local
   flow (commit, push) is not blocked; the owner is told the report was not sent and how to send it again.

---

### User Story 3 - GitHub refuses to merge a pull request without a fully passing local test report (Priority: P1)

The repository becomes public (owner decision 2026-12-01), so GitHub can protect `develop` and `main`: a pull request
into either branch can be merged only when every required check of its newest commit is green, and the required set
includes every local check item (each step of the full check and each integration platform) as well as the GitHub
checks. Changes reach
`develop` and `main` only through such pull requests.

**Why this priority**: it is what the owner asked for ("a PR must have a fully passing local test report"); without
it the reported checks are information only.

**Independent Test**: verified automatically: every local commit compares GitHub's protection with the planned one,
and every pushed head is checked for GitHub calling the pull request blocked exactly when a required check is not
green (FR-017). Supplementary demonstration: a pull request whose head has no local integration report is blocked;
after the report it can be merged; a direct push to `develop` is refused.

**Acceptance Scenarios**:

1. **Given** a pull request's newest commit has a failing, missing or still running required check, **When** the owner
   looks at the pull request, **Then** GitHub blocks the merge and names each such check.
2. **Given** every required check is green, **When** the owner merges, **Then** GitHub allows it.
3. **Given** a local report exists only for an older commit of the branch, **When** a new commit is pushed without a
   local run, **Then** the pull request is blocked again (reports never carry over to another commit).
4. **Given** someone pushes directly to `develop` or `main` (not through a pull request), **When** the push arrives,
   **Then** GitHub refuses it.
5. **Given** the public repository is about to be created, **When** it is published, **Then** an audit of the
   rewritten history has confirmed that it contains no secret, key, token, password or private personal data, that no
   commit carries the owner's personal e-mail address, and the owner confirmed the publication.
6. **Given** the public repository exists, **When** anyone fetches every ref it has, **Then** no object carries the
   owner's personal e-mail address (no pull request ref or branch of the old repository was carried over).

---

### User Story 4 - Local and GitHub flows are documented as two separate flows (Priority: P3)

A developer reading README and CLAUDE.md sees which checks run where: locally (hooks, scripts, logs in `.dev/logs/`),
on GitHub (which checks, when they run, where their output is), and which local results appear on GitHub. Running a
GitHub check locally gives the same result as on GitHub.

**Why this priority**: needed to maintain the two flows, but useful only once they exist.

**Independent Test**: the README test of 019 (extended) fails when a check named in the documents does not exist in
the GitHub workflow or the scripts, or the reverse.

**Acceptance Scenarios**:

1. **Given** README, **When** a developer looks for "where does check X run", **Then** a table lists every check with
   where it runs (local / GitHub / both), when, and where its output is.
2. **Given** a check is added to or removed from the GitHub flow, **When** the documents are not updated, **Then** an
   automated test fails.

---

### Edge Cases

- A service used by the integration tests refuses requests from the hosted runners' region: the trial showed it on
  every run, so the integration tests run only locally (FR-013) and no GitHub check depends on a service's region.
- The timing tests (`*_perf_test.dart`) have budgets measured on the owner's machine; on a slower hosted runner they
  could fail without a code change. They must not be loosened (Constitution III); the GitHub flow either runs them as a
  separate check whose result is clearly attributed to the runner, or leaves them to the local flow, decided in the plan
  with the owner's approval.
- Tests that depend on the owner's environment (git user, `/mnt/e` paths, WSL, the Android SDK, the hooks being
  installed) must pass on a clean hosted machine or be fake-driven already (as the emulator and device script tests
  are); a test that cannot is reported, not skipped.
- GitHub does not run the checks (an outage, a disabled workflow): the pull request shows them as not run and stays
  blocked; nothing treats "not run" as green.
- The merge flow under protection: the local merge hook (full check, integration tests, session-log note) and the
  "develop follows main" fast-forward of `sync_develop.sh` were built for local merges and direct pushes. The plan
  states the new flow (for example: the branch is brought up to date with its target first, so the reported checks
  of its head cover exactly what the merge produces; the merge is made on GitHub; the session-log requirement becomes a
  check GitHub can see) and that `develop` no longer follows `main` (FR-014), without weakening any of today's checks.
- The web integration tests on GitHub depend on real services that may refuse the runners' region or be briefly
  down: their check is separate from the regular checks, and whether it is required is decided by the owner from a
  trial run recorded in the plan; a regional refusal is reported as such, not as a code failure.
- Making the repository public exposes its whole history: the audit (User Story 3, scenario 5) covers every commit,
  not only the current tree; anything found is reported to the owner before publication, never silently rewritten.
- Rewriting changes every commit SHA: documents that cite old SHAs keep them as written (history is not edited), and
  the mapping table of FR-016 resolves them; local branches not pushed before the rewrite (for example this feature's
  own branch) are included in the rewrite, so no work is left on the old history.
- Pushes of `develop` or `main` themselves (the merge commits GitHub makes) also run the GitHub checks.
- Commits made without the pre-commit hook (a rebase, which git does not hook per commit; a cherry-pick; a commit on
  a machine without the hooks): they have no local results, so their pull request stays blocked until the owner runs
  the local checks on that commit with one command and the results are reported.
- Every commit now takes the full check plus the integration tests (about 4 + 2.5 minutes today) and needs the
  emulator and the real services; a commit made while a service is down or offline is cancelled like any failing
  check, never let through.
- A failing local check cancels the commit, so a commit made through the hook normally carries passing local results;
  failing local reports come only from the explicit command of the previous case.
- `git commit -a` (and `git commit <paths>`) hands the hook a temporary index through git's environment: the
  results belong to the tree of that index, and the checks themselves must not inherit it (on 2026-12-01 a
  `git commit -a` failed tests that create throwaway repositories, exit 128, because they read the inherited index).
- Pushes that only change documents still run the checks (the README test reads documents); no path filters that
  could skip a test that reads a changed file.
- The Flutter version on GitHub differs from the owner's: the GitHub flow pins the same Flutter version as the local
  machine, recorded in one place, so a version bump is a deliberate change.
- A pull request from a fork (possible once the repository is public): the GitHub checks run under GitHub's default
  rules for outside contributors (no secrets; first-time contributors wait for the owner's approval); it cannot carry
  local reports, so it cannot be merged until the owner runs the local checks on its commit and reports them.
- Secrets: the GitHub flow needs no secrets (all services used by the unit tests are faked); reporting local results
  uses the owner's existing GitHub sign-in on the machine, never a token stored in the repository.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The repository MUST contain a GitHub workflow that runs on every push to any branch and on every pull
  request into `develop` or `main`, for the newest commit.
- **FR-002**: The GitHub workflow MUST run the analyzer, the unit and widget tests, the language check and the tests
  of the scripts and git hooks, each reported as a separately named check, by calling the same project scripts the
  local flow uses (one set of rules).
- **FR-003**: Each GitHub check MUST show the same failure summary as the local script and keep the full log available
  for download from the run.
- **FR-004**: The GitHub workflow MUST use the same Flutter version as the local machine, recorded in one versioned
  place in the repository.
- **FR-005**: The GitHub workflow MUST NOT need any secret, and its regular checks (FR-002) MUST NOT contact the real
  market, on-chain or icon services.
- **FR-006**: Every local check item MUST be reported to GitHub as its own check, automatically when a branch is
  pushed, on the exact commit it ran on: each step of the full check and each integration platform (Android emulator,
  headless Chrome); the items are those of the item list (data-model.md "Check item"). Names
  are recognisably local (for example `local/analyze`, `local/integration-web`); each carries a short summary (pass /
  fail, counts, duration). The list of items comes from one place, so a step added to the full check is reported and
  required without a second edit; the owner can also resend the reports of a commit by one command.
- **FR-007**: A local result MUST NOT be reported for a commit whose content differs from what was checked
  (uncommitted changes, a later commit).
- **FR-008**: Failing to report to GitHub (offline, not signed in) MUST NOT block a local commit or push; the owner is
  told and can resend.
- **FR-009**: `develop` and `main` MUST be protected on GitHub: changes only through pull requests, merged only when
  every required check of the newest commit is green; the required set MUST include every local check item of FR-006,
  and is listed in one versioned place in the repository together with a way to apply it; an automated test fails
  when the required set and the local item list disagree.
- **FR-010**: Before publication, an audit of the current tree and the whole history MUST report any secret, key,
  token, password or private personal data to the owner; publication happens only after the owner confirms.
- **FR-011**: README and CLAUDE.md MUST describe the two flows with a table of every check: where it runs, when, and
  where its output is; an automated test MUST fail when the table and the workflow or scripts disagree.
- **FR-012**: No check is weakened or skipped to make the GitHub flow pass (Constitution III): a test that fails on a
  clean machine is fixed or reported to the owner, not excluded.
- **FR-013**: The integration tests (Android emulator and headless Chrome, real services) MUST run in the local flow
  and be reported and required as local checks; after the trial runs the web part was taken off GitHub (owner decision
  2026-12-01: a market service refuses the hosted runners' region on every run), so no GitHub check depends on a
  service's regional policy.
- **FR-014**: Merges into `develop` and `main` MUST be made on GitHub through pull requests; the session-log handoff
  requirement MUST keep working under the protection of FR-009 (as a check GitHub requires for pull requests into
  `develop`), without bypassing it; the "develop follows main" fast-forward is dropped, since it would push to a
  protected branch: `develop` and `main` may differ by `main`'s merge commits (owner-confirmed design, 2026-12-01); the
  local flow (pre-commit checks, logs in `.dev/logs/`) keeps working when GitHub is unreachable: the one item that
  needs GitHub (the protection comparison of FR-017) is then marked "not verified" instead of passing or failing, the
  commit proceeds, and that item gets no recorded result, so the pull request shows it missing until it is checked
  again (owner decision 2026-12-01).
- **FR-015**: The pre-commit hook MUST run the full check and then the integration tests (Android emulator and
  headless Chrome) for every commit, and cancel the commit when either fails, as the merge hook did for merges until
  now; the local merge-only integration step is removed, since no merge into `develop` or `main` is made locally.
  Nothing skips either step (Constitution III).
- **FR-016**: The public repository MUST be a new GitHub repository holding the whole history rewritten so that every
  author and committer address is the owner's GitHub noreply address (names, dates, messages and contents unchanged);
  `origin` then points at it, the old private repository is kept (renamed) as an archive until the owner decides, the
  local git identity uses the noreply address, and a table maps every commit SHA cited in `docs/` and `specs/` to its
  new SHA.
- **FR-017**: The GitHub side of the flow MUST be verified without a person: on every local commit, the protection of
  `develop` and `main` on GitHub is compared with the planned one (a difference fails the commit; GitHub unreachable →
  "not verified", FR-014); after every push, every pushed head of the branch's pull request, the newest included once
  its GitHub checks have finished, is checked for every required context, the time GitHub took
  to show the `ci/*` results (SC-001) and the `local/*` reports (SC-006), and that GitHub calls the pull request
  blocked exactly when a required check is not green (SC-005, only where the branch is protected); the outcome is
  logged and shown at the next session start.

### Key Entities

- **Check**: a named verification with a result (pending, passed, failed) attached to one commit, shown by GitHub on
  the commit and its pull requests. Its origin is either the GitHub workflow or a local run.
- **Local check item**: one step of the local flow (a step of the full check or one integration platform), the unit
  that is reported and required on its own.
- **Local check report**: the result of one local check item (check name, commit, verdict, summary, time) sent to
  GitHub for that commit.
- **Required check set**: the list of checks that must be green before a merge into `develop` or `main`.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Every pull request into `develop` or `main` shows a result for every check of the GitHub flow within
  15 minutes of the push, measured automatically from GitHub's own timestamps for every pushed head.
- **SC-002**: The GitHub flow and the local flow cannot disagree by construction: every shared check runs the same
  project command on both sides (`scripts/check.sh --only <item>`), and an automated test fails when the workflow runs
  anything else for an item; a difference on the same commit can then only come from the machine, and such a
  difference is reported to the owner (FR-012).
- **SC-003**: Each check item runs alone in its own GitHub check, so a deliberately broken analyzer rule, unit test,
  language rule or script test turns exactly its own check red, with the failure summary naming the broken file or
  test; verified by automated tests of the single-item run and of the workflow's one-job-per-item shape, and shown once
  on GitHub.
- **SC-004**: After a local run on a pushed commit, the pull request shows one local check per item of FR-006 for that
  commit (all of them, none merged into another); on a commit without a local run, none is shown; a run where one item
  failed shows exactly that item red.
- **SC-005**: A pull request into `develop` or `main` whose newest commit has a red, missing or running required check
  cannot be merged, and a direct push to either branch is refused. Verified automatically on every local commit (the
  protection GitHub applies equals the planned one) and for every pushed head of a pull request (GitHub reports it
  blocked whenever a required check is not green).
- **SC-006**: Pushing a branch whose head passed the local checks shows every local check item on GitHub within 1 minute
  of the push, with no command besides `git push`, measured automatically for every push.
- **SC-007**: The pre-publication audit finds no secret in the tree or history, or every finding is resolved with the
  owner, before the repository becomes public; a fetch of every ref of the public repository finds 0 commits carrying
  the owner's personal e-mail address.

## Assumptions

- The GitHub remote and the `gh` sign-in stay; the "pull request on GitHub, merge locally" flow of 2026-11-30 is
  replaced by the flow of FR-014 (the owner's choice of protection on GitHub implies it).
- GitHub-hosted Linux runners are used; no self-hosted runner on the owner's machine (in a public repository it would
  run code from pull requests on the owner's machine).
- The Android emulator integration tests stay in the local flow; their result reaches GitHub only through the local
  check reports of User Story 2. The web integration tests ran on GitHub during the trial only (FR-013).
- A local report is a statement made with the owner's GitHub sign-in; GitHub cannot verify that the tests really ran.
  This is accepted: the repository has a single maintainer, and the reports are protected by the commit binding of
  FR-007, not by cryptography.
- The tests of the scripts and git hooks already run against fake tools and throwaway repositories, so they can run
  on a clean Linux machine; any that cannot is a bug to fix in this feature.
- Adding a GitHub workflow adds no package to `pubspec.yaml` (Constitution IV); third-party workflow steps, if any, are
  limited to GitHub's and Flutter's own and are pinned, with the reason recorded in `research.md`.
- The constitution's Development Workflow says the integration tests run "before every merge into `develop` and
  `main`; the merge hook runs them". FR-014 and FR-015 change that (every commit, merges on GitHub), so the feature
  includes a constitution amendment through `/speckit-constitution` with the owner's approval; CLAUDE.md ("Git
  Branches", "Development Workflow") is updated to match.
