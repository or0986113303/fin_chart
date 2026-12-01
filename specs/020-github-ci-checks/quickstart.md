# Quickstart: Separate GitHub and Local Test Flows

**Feature**: `020-github-ci-checks` | **Date**: 2026-12-01

These steps walk through the result; every rule they show is also covered by the automated tests of
[contracts/check-flows.md](contracts/check-flows.md). Prerequisites: the dev config installed
(`scripts/install_dev_config.sh`), `gh` signed in, the emulator set up (`scripts/emulator.sh --dry-run` clean).

## 1. Local flow: every commit runs everything

```bash
scripts/check.sh --list          # every item: where it runs, what GitHub requires
git commit -m "..."              # pre-commit: full check + integration (device, web); results in .dev/checks/<tree>.tsv
```

Expected: the result table lists every item including `integration-device` and `integration-web`; a failure cancels
the commit; with uncommitted extra changes the hook says the results were not recorded.

## 2. Push: local results appear on GitHub

```bash
git push -u origin <branch>
gh pr create --base develop      # first push of the branch
gh pr checks                     # within a minute: one local/<item> per item, ci/<item> pending or done
cat .dev/logs/report-latest.log  # what the reporter posted
git push                         # a later push: the earlier head is verified automatically
cat .dev/logs/verify-latest.log  # contexts present, ci/* ≤ 15 min, local/* ≤ 60 s, blocked state (research D14)
```

Expected: every `local/*` check is green on the head commit; the `ci/*` checks finish within 15 minutes (SC-001).

## 3. A commit without local results

```bash
git rebase develop               # new trees, no pre-commit per commit
git push --force-with-lease
gh pr checks                     # local/* "Expected": the pull request is blocked
scripts/report_checks.sh --run HEAD   # runs every local item on the clean tree and reports
```

## 4. Merging

```bash
git merge develop && git push    # only when develop moved (strict on develop)
gh pr merge --merge              # allowed only when every required check is green
git checkout develop && git pull
```

Release: `gh pr create --base main --head develop`, then `gh pr merge --merge`; `develop` is not moved to `main`.

## 5. Protection and publication (one time)

```bash
# research D13: rewrite a mirror in .dev/publish/ to the noreply address, then
scripts/publish_audit.sh --repo .dev/publish/fin_chart.git   # 0 findings before publishing
# owner confirms; old repository renamed fin_chart-archive; new public fin_chart created and pushed
scripts/publish_audit.sh --repo https://github.com/<owner>/fin_chart.git   # 0 findings on what GitHub serves
git log --format='%ae %ce' | sort -u   # only the noreply address
scripts/github_protection.sh     # shows the planned protection and the difference
scripts/github_protection.sh --apply
git push origin HEAD:develop     # refused: changes only through pull requests
scripts/check.sh --only github-settings   # GitHub's protection equals the planned one (also on every commit)
```
