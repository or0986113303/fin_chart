# Contract: Git settings of the development setup (031)

`scripts/install_dev_config.sh [-y]`, inside a git repository, after mirroring `dev_config/`:

- G1 sets `core.hooksPath` to `dev_config/git/hooks` (unchanged).
- G2 never writes `branch.develop.mergeOptions` or `branch.main.mergeOptions`.
- G3 removes every value of `branch.develop.mergeOptions` and `branch.main.mergeOptions` left by an earlier run; succeeds
  when there is none; leaves other branches' `mergeOptions` and every other key alone.
- G4 sets `pull.ff` to `only` in the repository configuration (never `--global`).
- G5 prints, before the confirmation, `Git: core.hooksPath = dev_config/git/hooks ...` and a line saying pulls only
  fast-forward and forced merge commits on develop / main are removed; it no longer prints `--no-ff`.
- G6 a second run succeeds and leaves the same settings.

Behaviour the settings give (verified by the same tests):

- G7 after the remote `develop` moved and the local `develop` has no own commits, `git pull` moves the local branch to the
  remote commit: no new commit, no hook run (`FAKE_HOOK_CALLS` unchanged).
- G8 when the local branch has commits the remote lacks, `git pull` fails and changes nothing (no merge commit, no hook).
- G9 `git merge develop` on a work branch with its own commits still makes a merge commit and runs the merge hook (the
  fake full check is called once).

Outside a git repository the git settings are skipped with the existing note.
