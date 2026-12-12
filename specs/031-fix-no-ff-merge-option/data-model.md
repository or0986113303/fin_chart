# Data Model: Bug fix: the dev setup re-adds forced merge commits on develop and main (031)

Nothing in the app changes. The only data are repository-local git settings written by `scripts/install_dev_config.sh`
(never the global configuration).

## Repository git settings after the script ran

| Key | Value | Rule |
| --- | --- | --- |
| `core.hooksPath` | `dev_config/git/hooks` | unchanged (020) |
| `pull.ff` | `only` | set on every run (research D3) |
| `branch.develop.mergeOptions` | absent | removed when present, every value (`--unset-all`, research D2) |
| `branch.main.mergeOptions` | absent | the same |
| any other key | unchanged | e.g. another branch's `mergeOptions` stays |

## Transitions

- Repository without the old setting → the run adds `pull.ff only`, nothing to remove.
- Repository with `branch.develop.mergeOptions --no-ff` and / or `branch.main.mergeOptions --no-ff` → both removed,
  `pull.ff only` added.
- A second run → no change.
- Not a git repository → git settings skipped, as before.
