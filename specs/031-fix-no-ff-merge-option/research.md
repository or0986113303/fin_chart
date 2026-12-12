# Research: Bug fix: the dev setup re-adds forced merge commits on develop and main (031)

## D1. Why the setting existed and why it can go

**Decision**: stop setting `branch.develop.mergeOptions` and `branch.main.mergeOptions` (`--no-ff`).

**Rationale**: the setting came with the local merge flow of 014 / early 020: branches were merged into `develop` and
`main` on the owner's machine and pushed, and the merge hook ran the checks; a fast-forward merge makes no commit and
runs no hook, so a merge commit was forced. Since 020 both branches are protected (pull requests only, admins included,
no direct pushes), so a local merge into them cannot reach GitHub; the checks run on the work branch's commits
(pre-commit) and as required GitHub checks. The setting's only remaining effect is on `git pull`, which merges the
remote branch into the local one: with `--no-ff` it builds a merge commit GitHub does not have and runs the full check
(reproduced on 2026-12-12 after pull request #13). The owner removed it by hand on 2026-12-06; the script re-added it.

**Alternatives**: keep it and tell everyone to use `git pull --ff-only` (the script would keep producing the trap;
rejected); set it only for `main` (same trap after release merges).

## D2. Removing an existing setting

**Decision**: for `develop` and `main`, `git config --unset-all branch.<b>.mergeOptions` when present (`git config
--get-all` first, so a repository without it is not an error); leave every other branch and setting alone.

**Rationale**: FR-002; the owner's repository carries the setting now, and running the fixed script once must clean
it, without hand edits of `.git/config`. `--unset-all` also covers a key written twice. Exit status 5 of `--unset`
(key absent) must not stop the script, which runs with `set -e`.

## D3. Fast-forward-only pulls

**Decision**: `git config pull.ff only` in the repository (never `--global`).

**Rationale**: FR-003, a second guard: even if some other setting or a future script asked for a merge, a pull that
cannot fast-forward is refused with git's own message ("Not possible to fast-forward, aborting.") instead of building a
commit. Work branches are brought up to date with an explicit `git merge develop` (CLAUDE.md), which `pull.ff` does not
affect, and which still runs the merge hook.

**Alternatives**: `pull.rebase true` (rewrites local commits silently; rejected); nothing (the trap could come back from
another setting).

## D4. Where the test lives and what it runs

**Decision**: new cases in `scripts/test_git_hooks.sh` (item `git-hook-tests`, both, required). Each case copies the
real `scripts/install_dev_config.sh` and the real `dev_config/git/hooks/` into a throwaway repository that has empty
`dev_config/claude/` and `dev_config/vscode/` and a bare remote; the full check called by the hooks is the existing fake
(`FIN_CHART_CHECK_SCRIPT`, recording calls in `FAKE_HOOK_CALLS`), so "no hook ran" and "the merge hook ran" are
observable.

**Rationale**: tests the exact script the owner runs (no extraction into a new file); `rsync` and `git` are already on
the development machine and on GitHub's Ubuntu runners; no network. The install script's `check_speckit_synced` returns
early without `.claude/skills/`, and `-y` skips the prompt.

**Alternatives**: move the git settings into a new `scripts/git_settings.sh` (one more file and a second entry point for
the same three settings; rejected); a new check item (the git settings belong to the hooks the existing item tests).

## D5. Documents

**Decision**: CLAUDE.md "Git Branches" says "then `git pull --ff-only` on `develop`" (explicit even though `pull.ff`
makes plain `git pull` safe, so the instruction stays right on a machine where the script has not run yet); the
install script's header and summary lines describe `pull.ff only` and the removal; architecture.md gains a Decision Log
entry. README mentions only that the script installs the hooks, so it does not change.
