# Bug fix: the dev setup re-adds forced merge commits on develop and main (legacy design format)

- Date: 2026-12-12
- Branch: `031-fix-no-ff-merge-option`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from `spec.md` on its own, without
> copying from `plan.md`, so `format-comparison.md` can compare the two. A bug fix keeps it short.

## Background and Goals

Pulling `develop` after a pull request was merged on GitHub built a local merge commit and ran the full check (more
than ten minutes). The cause is the development setup: it forces merge commits on `develop` and `main`, a rule from the
time those branches were merged on the owner's machine. The owner removed the setting once; the setup put it back.
Goal: updating a local branch after a GitHub merge is instant and creates nothing, for good.

## Requirements and Constraints

- The setup no longer forces merge commits on `develop` / `main` and removes the setting where it exists.
- A pull that cannot simply move the branch forward is refused rather than turned into a merge.
- No hook is weakened: commits and explicit merges on work branches still run their checks.
- Only repository-local git settings; the owner's global git configuration is never touched.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Remove the setting by hand again and document `git pull --ff-only` | No code change | The setup re-adds it on its next run (exactly what happened); relies on memory |
| B | Change the setup: stop writing the setting, delete it when present, make pulls fast-forward only | Fixes the cause; cleans existing repositories on the next run; a second guard against any merge on pull | One script change and its tests |
| C | Keep the setting, but replace `git pull` with a fetch plus reset in the documented steps | Avoids the merge commit | Reset can throw away local work; the trap stays for anyone who types `git pull` |

**Choice**: Option B, the only one that removes the cause and survives the next setup run.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph devSetup["development setup"]
    I["scripts/install_dev_config.sh"]:::changed
    T["scripts/test_git_hooks.sh"]:::changed
  end
  G[(".git/config<br/>hooksPath, pull.ff only<br/>no mergeOptions on develop / main")]:::changed
  H["dev_config/git/hooks<br/>pre-commit, pre-merge-commit, pre-push"]
  I --> G
  G --> H
  T -- "runs the real script in throwaway repositories" --> I
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["Pull request merged on GitHub"] --> B["git pull on local develop"]
  B --> C{"local branch has own commits?"}
  C -- no --> D["fast-forward to GitHub's commit<br/>no commit, no hook"]
  C -- yes --> E["refused by pull.ff only<br/>nothing changes"]
  F["work branch: git merge develop"] --> G["merge commit + merge hook (unchanged)"]
```

### Class diagram (inheritance and dependencies)

No classes: shell script and git settings only.

```mermaid
classDiagram
  class install_dev_config_sh {
    mirror dev_config()
    set core.hooksPath()
    set pull.ff only()
    unset branch mergeOptions(develop, main)
  }
  class test_git_hooks_sh {
    throwaway repo with remote()
    fake full check()
  }
  test_git_hooks_sh ..> install_dev_config_sh : runs
```

### Data and persistence

`.git/config` of the repository: `pull.ff = only` added; `branch.develop.mergeOptions` and `branch.main.mergeOptions`
deleted. Nothing in the app.

## Impact on Existing Code

- `scripts/install_dev_config.sh`: the git block, its header comment and the printed summary.
- `scripts/test_git_hooks.sh`: new cases.
- CLAUDE.md "Git Branches": pull with `--ff-only` after a GitHub merge.
- Existing repositories are cleaned the next time the script runs.

## Test Plan

- Script tests in throwaway repositories with a remote: fresh run, run over the old setting, repeated run, pull after
  the remote moved (no commit, no hook), pull that would need a merge (refused), explicit merge on a work branch (merge
  commit and hook), other branches' settings untouched.

## Open Items

- None.

## Decision Log

Where the implementation differs from this design, and why.

- 2026-12-12: no difference in the fix itself. The tests also check the script's header, a run outside a git repository
  and CLAUDE.md (added after the first `/speckit-analyze`), and they hide the owner's global git configuration, so a
  global `pull.rebase` cannot change what they see. Running the old script over a key written twice showed a second
  defect: it stopped under `set -e`; the fixed script removes every value.
