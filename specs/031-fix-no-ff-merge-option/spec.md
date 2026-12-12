# Feature Specification: Bug fix: the dev setup re-adds forced merge commits on develop and main

**Feature Branch**: `031-fix-no-ff-merge-option`

**Created**: 2026-12-12

**Status**: Implemented

**Input**: User description: "Bug fix: scripts/install_dev_config.sh sets branch.develop / branch.main mergeOptions = --no-ff on every run (a leftover of the local merge flow from before 020). Since develop and main are protected and merged only on GitHub, the setting only does harm: after a GitHub merge, `git pull` on develop builds a local merge commit that origin does not have and runs the full pre-merge-commit check (reproduced on 2026-12-12 after PR #13; the owner had removed the setting on 2026-12-06 but the install script re-added it). Fix: the install script no longer sets mergeOptions, actively removes an existing mergeOptions for develop and main, and sets pull.ff = only so a pull that would need a merge commit is refused; script tests prove it; documents updated."

## Clarifications

### Session 2026-12-12

- Q: Which fix? → A: Change the setup: stop writing `mergeOptions` for `develop` / `main`, remove it where present, and
  make pulls fast-forward only (owner, after the reproduction on 2026-12-12).
- Q: Design confirmation (research D1-D5, contract G1-G9, tests in `scripts/test_git_hooks.sh`)? → A: Confirmed as
  designed.

## Background

Before 020, `develop` and `main` were merged locally and pushed, and the merge hook ran the checks. A fast-forward merge
creates no commit and runs no hook, so the development setup forced a merge commit on both branches. Since 020 both
branches are protected and change only through pull requests merged on GitHub; a local merge pushed to them is refused.
The forced merge commit therefore protects nothing any more, but the setup still writes it on every run.

## Reproduction

1. Run the development setup (`scripts/install_dev_config.sh`); it reports "branch.develop / branch.main mergeOptions =
   --no-ff".
2. Merge a pull request into `develop` on GitHub.
3. On the local `develop`, pull from GitHub.
4. Observed: instead of moving to GitHub's `develop`, the pull starts a local merge commit that GitHub does not have,
   and the commit hook runs the full check (more than ten minutes, integration tests included). Seen on 2026-12-12
   after pull request #13; the owner had removed the setting by hand on 2026-12-06, and the setup put it back.
5. Expected: the pull moves the local branch to GitHub's state at once, with no new commit and no check run.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Pulling a merged branch never builds a local merge commit (Priority: P1)

After a pull request is merged on GitHub, the owner (or the assistant) updates the local `develop` or `main` by
pulling. The local branch becomes exactly GitHub's branch, without a new commit and without a check run, however often
the development setup has been run before.

**Why this priority**: it is the defect itself; every merge into `develop` and every release into `main` is followed
by such a pull.

**Independent Test**: in a throwaway repository with a remote, run the setup, advance the remote `develop`, pull on
the local `develop`, and check that the local branch equals the remote one and that no merge commit or hook run
happened.

**Acceptance Scenarios**:

1. **Given** the setup has run, **When** the remote `develop` (or `main`) moved ahead and the local branch has no own
   commits, **Then** a pull moves the local branch to the remote one with no new commit and no hook run.
2. **Given** a repository where an earlier setup left the forced merge commit setting on `develop` and `main`,
   **When** the setup runs again, **Then** the setting is gone for both branches.
3. **Given** the setup has run, **When** a pull would need a merge commit (the local branch has commits the remote
   lacks), **Then** the pull is refused with git's message and nothing is merged, instead of building a merge commit.

---

### User Story 2 - Hooks still check every commit and branch update (Priority: P2)

Removing the forced merge commit must not let changes skip the checks: commits still run the pre-commit check, and
bringing a work branch up to date with `develop` (an explicit merge on the work branch) still runs the merge hook.

**Why this priority**: the checks are the project's safety net (Constitution III); the fix must only remove a setting
that no longer protects anything.

**Independent Test**: in the same throwaway repository, an explicit merge of `develop` into a work branch that needs a
merge commit still runs the merge hook, and a commit still runs the commit hook.

**Acceptance Scenarios**:

1. **Given** the setup has run, **When** `develop` is merged into a work branch that has its own commits, **Then** a
   merge commit is made and the merge hook runs, as before.
2. **Given** the setup has run, **When** a commit is made, **Then** the commit hook runs, as before.

### Edge Cases

- The setup runs in a repository where the setting was never present: nothing to remove, no error.
- The setup runs twice in a row: the second run changes nothing and reports the same state.
- A pull on a work branch whose local and remote copies diverged is refused too; the owner merges explicitly
  (`git merge`), which still runs the merge hook.
- The setup runs outside a git repository: git settings are skipped as before.
- Other branches' merge settings and every other git setting are left untouched.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The development setup MUST NOT set a forced merge commit (`mergeOptions = --no-ff`) for `develop` or
  `main`.
- **FR-002**: The development setup MUST remove an existing `mergeOptions` setting of `develop` and `main` left by an
  earlier run, and MUST succeed when there is none.
- **FR-003**: The development setup MUST make pulls in the repository fast-forward only (`pull.ff = only`), so a pull
  that would need a merge commit is refused instead of building one.
- **FR-004**: The setup's own description and its printed summary MUST state the new behaviour and why (merges into
  `develop` and `main` happen on GitHub; pulls only fast-forward).
- **FR-005**: The commit hook, the merge hook and `core.hooksPath` MUST stay as they are; explicit merges that create a
  merge commit MUST still run the merge hook.
- **FR-006**: The behaviour MUST be verified by automated script tests in throwaway repositories (fresh setup, a
  repository with the old setting, a pull after the remote moved, a pull that would need a merge, an explicit merge on
  a work branch), run by an existing check item.
- **FR-007**: CLAUDE.md and the other documents that describe the merge flow MUST say to update the local branch with a
  fast-forward pull after a GitHub merge, and MUST no longer describe the forced merge commit.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: After any number of setup runs, updating the local `develop` or `main` after a GitHub merge takes no new
  commit and no check run in 100 % of the tested cases.
- **SC-002**: A repository that carried the old setting is clean after one setup run (0 forced merge settings left on
  `develop` and `main`).
- **SC-003**: No check is weakened: every commit and every explicit branch merge that creates a commit still runs its
  hook (verified by the script tests and the existing hook tests).

## Assumptions

- The pull settings are repository-local (never the owner's global git configuration).
- Work branches are updated from `develop` with an explicit `git merge develop` (CLAUDE.md "Git Branches"), not with a
  pull, so refusing non-fast-forward pulls does not get in the way.
- The current repository still carries the old setting (re-added on 2026-12-12); running the fixed setup once is how it
  is removed, so no hand edit of `.git/config` is needed.
- The fix touches only the development setup, its tests and documents; no app code changes.
