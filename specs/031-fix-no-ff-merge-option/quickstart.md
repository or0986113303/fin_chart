# Quickstart: Bug fix: the dev setup re-adds forced merge commits on develop and main (031)

## Automated

```bash
bash scripts/test_git_hooks.sh      # cases of contracts/install-git-settings.md G1-G9 among the hook tests
scripts/check.sh                    # every item; git-hook-tests runs them, also on GitHub (ci/git-hook-tests)
```

## On the owner's repository (after the fix is merged)

```bash
bash scripts/install_dev_config.sh -y
git config --get-all branch.develop.mergeOptions   # prints nothing
git config --get-all branch.main.mergeOptions      # prints nothing
git config pull.ff                                 # only
```

After the next pull request is merged on GitHub, `git pull` on `develop` moves the branch to GitHub's merge commit at
once: no merge commit, no check run. These commands only supplement the automated cases above.
