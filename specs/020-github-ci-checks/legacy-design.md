# GitHub and Local Check Flows (legacy design format)

- Date: 2026-12-01
- Branch: `020-github-ci-checks`
- Status: Confirmed (2026-12-01)

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec without copying `plan.md`,
> so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

The project got a GitHub remote on 2026-11-30, but every check still lives on the owner's machine: the pre-commit hook
runs the full check, the merge hook runs the integration tests before merges into `develop` and `main`. A pull request
on GitHub shows nothing, so a reviewer cannot see whether the branch passed. The owner wants:

- GitHub to run the checks it can run itself, each visible on the pull request;
- the local results (especially the integration tests, which need the emulator) to show on GitHub, item by item;
- GitHub to refuse a pull request without a complete, passing local report; for that the repository becomes public
  (the free plan cannot protect branches of a private repository);
- since merges then happen on GitHub, the local checks to run on every commit instead of on merges.

## Requirements and Constraints

- Functional: one GitHub check per check item; local results reported per item on `git push` for the exact content
  that was checked; `develop` / `main` accept only pull requests with every required check green; web integration
  tests also on GitHub; the handoff note still required for feature branches; documents list where each check runs.
- Non-functional: GitHub results within 15 minutes; local reports within a minute of the push; no secrets in the
  workflow; a failing report never blocks a push.
- Constraints: Constitution III (no check skipped or loosened, no hook bypass); Constitution IV (no package);
  GitHub accepts statuses only for commits it already has; git has no post-push hook; hosted runners are in another
  region than the owner (some market services refuse them); timing budgets were measured on the owner's machine;
  publishing exposes the whole history (every commit carries the owner's e-mail address).

## Options

**Where local results come from and how they reach GitHub**

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Save per-item results keyed by the content (tree) in pre-commit; on push, a background job waits for the commits to appear on GitHub and posts one status per item with the owner's `gh` | Plain `git push`; results follow the content (amend, identical rebase); no workflow involved | Background process; failures reported later, not in the push output |
| B | Store results in git notes, push the notes ref along with the branch, let a workflow turn them into statuses | Visible in git; no background process | A workflow posting "local" results; notes ref management; races between the branch and notes pushes |
| C | A `scripts/push.sh` wrapper that pushes, then posts synchronously | Simple, errors shown at once | The owner asked for plain `git push`; forgetting the wrapper leaves PRs blocked |

**Choice**: A, because it keeps `git push` unchanged, binds results to content, and needs nothing on GitHub's side.

**How merges reach `develop` and `main`**

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Merge on GitHub; `develop` requires the branch to be up to date; `main` receives only `develop` | The head's local results cover the merged content; protection applies to everyone | Two lines (`develop`, `main`) no longer point at one commit after a release |
| B | Keep merging locally and push | Hooks keep running at merge time | Protection refuses the push; the merge commit has no reports |

**Choice**: A.

**Timing tests on GitHub**

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Run them on GitHub as an unrequired, separate check; required locally | Visible; runner noise cannot block | Two results that may disagree |
| B | Required on GitHub too | One rule everywhere | A slow runner blocks merges; pressure to loosen budgets |

**Choice**: A (confirmed by the owner on 2026-12-01).

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph local["Owner's machine"]
    list["check item list"]:::new
    check["scripts/check.sh"]:::changed
    itest["scripts/integration_test.sh"]:::changed
    preCommit["pre-commit hook"]:::changed
    prePush["pre-push hook"]:::new
    store[(".dev/checks/&lt;tree&gt;")]:::new
    reporter["report_checks.sh"]:::new
    protect["github_protection.sh"]:::new
    audit["publish_audit.sh"]:::new
  end
  subgraph github["GitHub"]
    wf["workflow: one job per CI item,<br/>integration-web, session-log"]:::new
    statuses[("commit statuses<br/>local/* and ci/*")]
    rules[("branch protection<br/>develop, main")]:::new
  end
  list --> check
  list --> wf
  list --> protect
  preCommit --> check
  check --> itest
  check --> store
  prePush --> reporter
  reporter --> store
  reporter -- "gh api statuses" --> statuses
  wf --> statuses
  protect -- "gh api protection" --> rules
  rules -. "reads" .-> statuses
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["git commit"] --> B["pre-commit: every local item<br/>(full check + device + web integration)"]
  B --> C{"all passed?"}
  C -- no --> X["commit cancelled"]
  C -- yes --> D{"working tree = index?"}
  D -- yes --> E["results saved for the tree"]
  D -- no --> F["not saved; told how to report later"]
  E --> G["git push"]
  F --> G
  G --> H["pre-push: start reporter, return at once"]
  H --> I["reporter waits for the commits on GitHub"]
  I --> J{"results for the tree?"}
  J -- yes --> K["one local/&lt;item&gt; status per item"]
  J -- no --> L["nothing posted: PR shows them missing"]
  G --> M["GitHub workflow: ci/&lt;item&gt; jobs"]
  K --> N{"all required green?"}
  M --> N
  N -- yes --> O["merge on GitHub allowed"]
  N -- no --> P["merge blocked"]
```

### Class diagram (inheritance and dependencies)

No Dart classes. Script dependencies:

```mermaid
classDiagram
  class check_items_sh {
    +list()
    +ci_json()
  }
  class check_sh {
    +run_all()
    +only(item)
    +record(tree)
  }
  class report_checks_sh {
    +report(rev)
    +after_push(shas)
    +run(rev)
  }
  class github_protection_sh {
    +show()
    +apply()
  }
  check_sh ..> check_items_sh : reads
  report_checks_sh ..> check_sh : --run
  report_checks_sh ..> check_items_sh : reads
  github_protection_sh ..> check_items_sh : reads
```

### Data and persistence

- Per-tree result file under `.dev/` (item, state, one-line summary, time); never committed; old files pruned.
- GitHub: commit statuses with contexts `local/<item>`, `ci/<item>`; branch protection of `develop` and `main`.
- Flutter version pinned in one file read by the workflow and checked locally.

## Impact on Existing Code

- `scripts/check.sh`: from a fixed sequence to the item list; integration runs added; results recorded.
- `dev_config/git/hooks/`: pre-commit simplified (no merge special case); pre-push added; post-merge / post-commit /
  sync script removed; session-log script usable from CI.
- `scripts/test_git_hooks.sh`: the merge cases are replaced by per-commit cases.
- Documents: README check table, CLAUDE.md branch rules, architecture, constitution amendment.
- No app code, no stored app data.

## Test Plan

- Unit-level: script tests with fake `gh` and fake item commands (recording, tree binding, reporting, missing results,
  offline `gh`, protection JSON, audit findings in a planted repository).
- Hooks: throwaway repositories (every commit runs every item; push never blocked; no hook moves `develop`).
- Dart: the item list, the workflow file and README's table agree.
- On GitHub: the feature's own pull request shows every check and is blocked until all required ones are green.

## Open Items

- Resolved 2026-12-01 (T056): the web integration tests run only locally; on GitHub Bybit refused the runners' region on
  every run.
- Resolved 2026-12-01: the owner's e-mail address in the history. GitHub keeps pull request refs, so rewriting in
  place would leave the old commits fetchable; the history is rewritten to the noreply address and pushed to a new
  public repository, the old private one is renamed and kept as an archive.

## Decision Log

- 2026-12-01 (T005): the check item gained an `output` field (`stream` / `tee` / `capture`): some scripts write
  their own log and print a summary, the script tests are captured as before, and the two integration platforms need
  separate logs (`integration_test.sh` always writes `integration-latest.log`). Recorded in data-model.md.
- 2026-12-01 (T019): `ci/session-log` lives in its own workflow (`session-log.yml`, pull requests only): GitHub counts
  a skipped required job as passed, and inside `checks.yml` it would be skipped on every push of the same commit.
- 2026-12-01 (T021, first GitHub run): Flutter reaches `PATH` through `$GITHUB_PATH` instead of a job-wide variable
  read by `scripts/_env.sh`: the variable leaked into the 006 hook test that hides dart. In the browser, Bybit's
  regional refusal is a CORS-less network failure, so the 403 / 451 marking cannot see it (research D7, Trial).
- 2026-12-01 (T025): the verification's judgement moved to a Dart tool, `tool/verify_checks.dart` (pure functions,
  unit-tested in `test/tool/verify_checks_test.dart`); `scripts/verify_pr_checks.sh` only fetches with `gh`, locks,
  waits and logs. `jq` is not installed on the owner's machine, and parsing GitHub's JSON in bash would need it.
  `scripts/check_items.sh --required <branch>` prints the required contexts for both the verifier and the protection
  script, so the required set is derived in one place.
- 2026-12-01 (T032): the session start shows unsent reports and failed verifications through
  `scripts/session_show.sh` (which `session_start.sh` runs), so a manual `scripts/session_show.sh` shows them too;
  `session_start.sh` starts the verifier.
- 2026-12-01 (T025): `scripts/check.sh` takes a test clock (`FIN_CHART_CLOCK`): with real `sleep`s the budget cases
  took 10 s, pushed `check-report-tests` over its own 20 s budget and were unstable at whole-second boundaries.
- 2026-12-01 (T033, first commit through the new hook): `FIN_CHART_RECORD_TREE` reached the items, so the
  `check.sh` runs inside `check-report-tests` recorded under the outer commit's tree and six cases failed in the hook
  only. `check.sh` now reads what it is handed and unsets it before running items (case 6a), as the hook does for git's
  variables (H7).
- 2026-12-01 (T042): the audit of the rewritten mirror found the audit test's own planted password literal; the test now
  builds it at run time and the rewrite also replaces the line in history (owner decision), so the published history
  audits clean.
- 2026-12-01 (T047, first CI run on the public repository): `pre-push` had been committed as `100644`: the repository
  lives on a mount with `core.fileMode false`, so `chmod +x` was not recorded, and git ignores a hook that is not
  executable on any fresh clone (cases 29 and 30 of `ci/git-hook-tests`). Fixed with `git update-index --chmod=+x`;
  case 33 checks that every hook is executable in git.
- 2026-12-01 (T047): the reporter records a pushed head for the verifier only after GitHub has it; the head of a
  refused push had become the "newest head" and the verifier stopped waiting for the real one (case 51a).
