# Contract: `scripts/integration_test.sh` and the merge hook

## Command line

```text
scripts/integration_test.sh [--device-only | --web-only] [--check] [--list] [-h | --help]
```

| Option | Behaviour |
| --- | --- |
| (none) | prerequisites → emulator (`scripts/emulator.sh --wait`) → device run → web run → summary |
| `--device-only` / `--web-only` | only that platform (the other is not reported as passed) |
| `--check` | prerequisites only; prints every missing part with its fix; exit 0 or 3 |
| `--list` | prints the manifest (`<group> <platforms> <covers>`); exit 0 |

## Prerequisites (all reported at once, exit 3)

| Part | Found by | Fix printed |
| --- | --- | --- |
| `flutter` | `FIN_CHART_FLUTTER` or `scripts/_env.sh` PATH | run `bootstrap.sh` |
| `adb`, emulator, AVD | `FIN_CHART_ADB`, `FIN_CHART_EMULATOR_SCRIPT` (`scripts/emulator.sh --dry-run`) | the emulator script's own fixes |
| Chrome | `FIN_CHART_CHROME`, `google-chrome` on PATH | install command for Google Chrome on Ubuntu |
| chromedriver, same major version as Chrome | `FIN_CHART_CHROMEDRIVER`, `chromedriver` on PATH | download command for the matching Chrome for Testing build |
| notification policy | `/etc/opt/chrome/policies/managed/fin_chart_tests.json` (`FIN_CHART_CHROME_POLICY_DIR`) | the `sudo` command that writes it (localhost only) |

`--device-only` checks only the device parts, `--web-only` only the web parts.

## Exit codes and output

| Code | Meaning |
| --- | --- |
| 0 | every applicable test passed |
| 1 | at least one test failed (summary lists `[FAIL]` lines) |
| 2 | usage error |
| 3 | prerequisites missing |
| 4 | the emulator did not boot within `FIN_CHART_BOOT_TIMEOUT` (emulator log path printed) |
| 5 | another integration run held `.dev/integration.lock` for more than `FIN_CHART_LOCK_TIMEOUT` (default 1200 s) |
| 6 | the run exceeded its time budget (`FIN_CHART_RUN_BUDGET` 600 s, `FIN_CHART_COLD_BUDGET` 900 s after a boot; SC-001), even if every test passed |
| 7 | the owner-data guard found the app uninstalled, its `flutter.` entries changed, test keys (`itest.`) left in the file, or the device offline so nothing could be checked (research D12); the restore or compare command for `.dev/integration-owner-prefs.xml` is printed |

Web run failures without their own code (exit 1, a `[FAIL] web …` line): chromedriver did not say "started
successfully" within `FIN_CHART_DRIVER_WAIT` (default 30 s; its output in `.dev/logs/integration-chromedriver.log`),
no free port between 4444 and 4543, `flutter drive` without summary lines (`web build`) or exiting non-zero with a
passing summary (`web run`). The platform left out by `--device-only` / `--web-only` is reported as
`[integration] <platform> run: not run (--<other>-only)`, never as passed.

Test names: device lines carry the group (`[pass] device market candles …`, from the expanded reporter); web lines
carry only the test description (`[pass] web candles …`), because the integration binding records widget tests by
their description and the group is not available there without `test_api` internals. Descriptions are unique across
groups, so a web line still names exactly one test.

No process started by a run keeps `.dev/integration.lock`: the emulator script, the permission poller and chromedriver
are started with file descriptor 9 closed (`9>&-`). An emulator started by the first run keeps running, and with the
lock inherited it blocked every later run until `FIN_CHART_LOCK_TIMEOUT` (found by T033, test 33a).

Logs: `.dev/logs/integration-latest.log` (full output of both runs), `integration-latest.status` (exit code), also a
timestamped copy as the other scripts keep. Summary lines on stdout as in data-model.md "Group result".

Side effects: an emulator started by the script stays running; one already running is never stopped; chromedriver is
started on a free port and always stopped (also on failure, `trap`); `pm grant` of `POST_NOTIFICATIONS` to
`com.example.fin_chart` (research D4); nothing is installed. The app's settings on the emulator are untouched: the
tests use the `itest.` preference prefix (research D12). One run at a time (`.dev/integration.lock`, research D13).

## Merge hook (`dev_config/git/hooks/pre-commit`, reached through `pre-merge-commit`)

> Superseded by 020 (`specs/020-github-ci-checks/`, constitution 2.2.0): the pre-commit hook runs the integration
> tests for every commit as items of `scripts/check.sh` (`integration-device`, `integration-web`), and merges into
> `develop` and `main` are made on GitHub through pull requests whose required checks include their reported results.
> The rules below describe the merge hook as 014 built it.

| Commit | On branch | Runs |
| --- | --- | --- |
| merge (`GIT_REFLOG_ACTION` merge*, or `MERGE_HEAD` exists) | `develop` or `main` | session log check (develop) → `scripts/check.sh` → `scripts/integration_test.sh` |
| merge | any other branch | session log check rules as today → `scripts/check.sh` |
| normal commit | any | `scripts/check.sh` |

A non-zero exit of any step cancels the commit with the step's log path. `FIN_CHART_CHECK_SCRIPT` and
`FIN_CHART_INTEGRATION_SCRIPT` override the two scripts for `scripts/test_git_hooks.sh` only; there is no variable that
skips a step.

## Test entries

| Entry | Platform | Run by |
| --- | --- | --- |
| `integration_test/device_test.dart` | Android emulator | `flutter test integration_test/device_test.dart -d <emulator id> --no-uninstall` (never without `--no-uninstall`: the default uninstall deletes the owner's app data, research D12) |
| `integration_test/web_test.dart` + `test_driver/integration_test.dart` | headless Chrome | `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/web_test.dart -d web-server --browser-name=chrome --headless --chrome-binary=<project>/scripts/integration_chrome.sh --driver-port=<free port>` (the wrapper drops the `--disable-notifications` that `flutter drive` adds, research D6; it must be executable, mode 100755 in git, because chromedriver runs it directly) |

`scripts/test.sh` (`flutter test` on `test/`) never runs `integration_test/`.
