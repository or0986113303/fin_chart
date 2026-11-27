# Quickstart: Automated Integration Tests

Everything below is also run automatically (the script by the merge hook, the script's logic and the hook by
`scripts/check.sh`); this guide is for setting up a machine and reading results.

## One-time setup

1. `scripts/integration_test.sh --check`: prints every missing part with its fix (research D3, D6). Apply them:
   the emulator parts as for `scripts/emulator.sh --dry-run`; Google Chrome and the matching chromedriver; the
   localhost notification policy (one `sudo` command, printed by `--check`).
2. `scripts/integration_test.sh --check` again: exit 0.

## Runs

3. `scripts/integration_test.sh --list`: the groups `notifier-device`, `notifier-web`, `market`, `onchain`, `app`
   with their platforms.
4. `scripts/integration_test.sh` with no emulator running: the emulator starts, the device run and the web run follow;
   the summary has `[pass]` lines for every applicable test and `[n/a]` lines for the groups of the other platform;
   exit 0 within 15 minutes (SC-001).
5. Again with the emulator running: reused, within 10 minutes.
6. Network failures are covered in every run by the negative control that points a repository at an unreachable
   address (`network:` reason); disconnecting the host is an optional extra and shows the same reasons (exit 1).

## Merges

7. Merge a branch into `develop`: after `scripts/check.sh`, the hook runs the integration tests; with a failing
   test the merge is cancelled and the summary is shown (contracts/integration-run.md "Merge hook").
8. A normal commit runs only `scripts/check.sh`.

Logs: `.dev/logs/integration-latest.log`, `integration-latest.status`, `integration-script-tests-latest.log`,
`git-hooks-tests-latest.log`.
