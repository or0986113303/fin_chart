# fin_chart

A Flutter market chart app (Android + Web) whose feature set follows the TradingView mobile app.

- Markets: Binance spot, Bybit spot and perpetual, Hyperliquid spot and perpetual, Coinbase spot; one search across
  all of them, and one failing market affects only its own entries
- Watchlist: live prices and the change since 00:00 UTC, manual order or a lasting sort per list, groups as separate
  lists, coin icons (letter badges otherwise) with the source on every entry
- Candlestick chart: 15m / 1h / 4h / 1d / 1w with a live newest candle, drag to scroll, pinch or mouse wheel to zoom,
  long press for the crosshair, the view remembered per symbol and interval; optional new and full moon marks and
  vertical date lines (day, week, month or year starts by interval) on every chart; drag the border between two
  panes to resize them (within limits; kept for every chart, a double tap on a border restores the default)
- Indicators per symbol: moving averages (MA / EMA, any period and color), Bollinger Bands, volume, Delta / CVD, RSI,
  MACD, MVRV Z-Score (on-chain data), daily USDT / USDC issuance and redemption (on-chain data), BTC / ETH coins held by
  holding time (more or less than a year) and, for BTC, by wallet balance (on-chain data); the pane order can be
  changed, and one setup can become the default
- Drawings per symbol: horizontal lines, trend lines, Fibonacci retracements, text notes and vertical lines (through
  every pane, labelled on the time axis) in a chosen colour and size; price alerts on lines, told in the app and by system notifications, with an alert list
- Languages: Traditional Chinese (default) and English, chosen in the app
- About: the app's version (or "development build") and the licences, from the watchlist menu
- Releases: tagged GitHub releases with notes and a debug-signed APK for trying the app, decided by the owner after
  every merge into `main` (`docs/RELEASING.md`)
- Everything is saved on the device

## 1. First-time setup (run once inside WSL)

Open a WSL terminal (Ubuntu) and run:

```bash
bash /mnt/e/SW/Code/flutter/fin_chart/bootstrap.sh
```

The script installs the Flutter SDK, the Android command-line tools, uv and the Spec Kit CLI
(`specify`), copies the project to `~/projects/fin_chart` (inside the WSL file system, where builds
and tests are much faster than on `E:\`), runs the first check, and finally opens the project in
VS Code in WSL mode. It asks for the sudo password.

After that, install the development settings (mirrors the VS Code tasks and the Claude Code hooks
and skills from `dev_config/` into `.vscode/` and `.claude/`):

```bash
cd ~/projects/fin_chart && bash scripts/install_dev_config.sh
```

This step is separate because the settings include items that run automatically (a task run when
the folder opens, Claude Code hooks and the command allow list); review `dev_config/` before
installing. The script shows the planned changes first: `.claude/` and `.vscode/` become identical to
`dev_config/`, so files that exist only in the installed copies are deleted
(`.claude/settings.local.json` and `.claude/worktrees/` are kept). Without this step, "analyze after
each edit" and "save / show the previous session" are not active; the other scripts
(`scripts/check.sh` and so on) still work manually.

> From then on, develop in `~/projects/fin_chart` inside WSL.
> `E:\SW\Code\flutter\fin_chart` is only the installation source and is not synced afterwards.
> Working on the Windows copy under `/mnt/e` also works (the owner does), but builds and tests are slower and Dart
> files must be changed through the editor tools, not shell commands (CLAUDE.md, "Development Workflow" item 6).

## 2. Daily development

In VS Code (the lower left corner shows "WSL: Ubuntu"):

| Action | How |
| --- | --- |
| Full check (every local item, integration tests included) | `Ctrl+Shift+P` → "Tasks: Run Test Task", or `scripts/check.sh` in a terminal |
| Tests only | Task "Test: unit and widget tests (log in .dev/logs)", or `scripts/test.sh` |
| Consistency tests only (documents against code, `test/consistency/`) | `scripts/test.sh --consistency` |
| Analyzer only | Task "Analyze: analyzer (log in .dev/logs)", or `scripts/analyze.sh` |
| Auto-fix lints | Task "Analyze: auto-fix, then analyze (dart fix + format)", or `scripts/analyze.sh --fix` |
| Run on Web | F5 with "fin_chart: Web (no debugging, reload-safe) http://localhost:8080", then open http://localhost:8080 in a Windows browser |
| Run on the Android emulator | F5 with "fin_chart: Android emulator (debug)" (section 3) |
| Run on a phone | Connect it (section 3), select it in the status bar, then F5 with "fin_chart: Android device (debug; the phone selected in the status bar)" |
| Integration tests (emulator and headless Chrome, real services) | `scripts/integration_test.sh` |

### Spec-driven workflow

Every change starts with a specification (GitHub Spec Kit). In Claude Code, on `develop`:

1. `/speckit-specify <what to build or fix>`: creates the branch `NNN-slug` and `specs/NNN-slug/spec.md`
2. `/speckit-clarify` (optional), `/speckit-plan`, `/speckit-tasks`, `/speckit-analyze`
3. `/speckit-implement`: implements the tasks, running `scripts/check.sh` after every phase

The rules are in `.specify/memory/constitution.md` and `CLAUDE.md`; the documents are indexed in
[specs/README.md](specs/README.md).

### How automated testing, analysis and fixing work

1. `scripts/test.sh` and `scripts/analyze.sh` save their full output in `.dev/logs/`
   (`test-latest.log`, `analyze-latest.log`, keeping the latest 20).
2. Open Claude Code in VS Code and describe the change. `CLAUDE.md` requires it to run
   `scripts/check.sh` after every change; on failure it reads the logs, explains the cause, proposes
   a fix, applies it and runs the check again until the analyzer reports zero issues and all tests pass.
3. Every time Claude edits a `.dart` file, a hook formats it and runs `dart analyze` on it, feeding
   problems straight back for fixing (`.claude/hooks/post_edit_analyze.sh`; needs the settings installed).

### Checks: local and on GitHub

Every check is an item of `scripts/check_items.sh`; the local flow, the GitHub workflow, the reports and the branch
protection are all derived from that list (feature 020).

- **Every commit** runs `scripts/check.sh` in the pre-commit hook, which hands over the committed tree and its parent
  tree. The items that run depend on what the commit changes ("Checks changes to" below; documents are `.md` files,
  code is every other file, feature 021):
  - **code only**, or **documents and code**: every local item below, the integration tests on the Android emulator
    and in headless Chrome included (several minutes; the emulator, Chrome and the real services are needed);
  - **documents only**: only `consistency` and `language` run (seconds);
  - **nothing** (for example a message-only amend): no item runs.

  An item that does not run carries the parent tree's recorded success, shown as
  `<item>: skipped (documents only; passed on parent tree <tree>)` and recorded as a success naming the tree where it
  last ran; an item without a recorded success on the parent tree runs anyway. When the kind cannot be trusted (the
  first commit, untracked files, a working tree that differs from what is committed) the run prints
  `change kind: not determined (<reason>)` and every item runs. A failing item cancels the commit. The results are
  recorded under the committed tree in `.dev/checks/`.
- **Manual runs** (`scripts/check.sh`, `scripts/check.sh --only <item>`, `scripts/report_checks.sh --run`) hand nothing
  over and run every selected item; no option or variable skips one.
- **`git push`** starts `scripts/report_checks.sh` in the background: once GitHub has the commit, every recorded
  result appears on it as a commit status `local/<item>` (`.dev/logs/report-latest.log`). A commit without recorded
  results (a rebase, a commit with other changes left out) gets none; report it with
  `scripts/report_checks.sh --run HEAD` on a clean checkout.
- **On GitHub**, `.github/workflows/checks.yml` runs every item marked "GitHub" as its own check `ci/<item>`
  (`scripts/check.sh --only <item>`, logs as artifacts) for every pushed commit, whatever it changes, and `.github/workflows/session-log.yml` checks that a pull
  request into `develop` has a handoff note in `docs/SESSION_LOG.md`.
- **Merging**: `develop` and `main` are protected (`scripts/github_protection.sh`): changes only through pull
  requests, merged on GitHub when every required check below is green; a branch must be up to date with `develop`
  first. Releases are pull requests from `develop` into `main`.
- **Verification**: after every push, `scripts/verify_pr_checks.sh` checks on GitHub that every required check of
  the pull request's heads is there, how long GitHub took, and that GitHub blocks the merge exactly when a required
  check is not green (`.dev/logs/verify-latest.log`); the session start shows a failed report or verification.

| Item | Runs locally | Runs on GitHub | Required on GitHub | Checks changes to | Log |
| --- | --- | --- | --- | --- | --- |
| `analyze` | yes | yes | `local/analyze`, `ci/analyze` | code | `.dev/logs/analyze-latest.log` |
| `test` | yes | yes | `local/test`, `ci/test` | code | `.dev/logs/test-latest.log` |
| `test-timing` | yes | no | `local/test-timing` (timing budgets of the owner's machine) | code | `.dev/logs/test-timing-latest.log` |
| `consistency` | yes | yes | `local/consistency`, `ci/consistency` | documents and code | `.dev/logs/consistency-latest.log` |
| `language` | yes | yes | `local/language`, `ci/language` | documents and code | `.dev/logs/language-latest.log` |
| `language-check-tests` | yes | yes | `local/language-check-tests`, `ci/language-check-tests` | code | `.dev/logs/language-check-tests-latest.log` |
| `emulator-script-tests` | yes | yes | `local/emulator-script-tests`, `ci/emulator-script-tests` | code | `.dev/logs/emulator-tests-latest.log` |
| `device-script-tests` | yes | yes | `local/device-script-tests`, `ci/device-script-tests` | code | `.dev/logs/android-device-tests-latest.log` |
| `integration-script-tests` | yes | yes | `local/integration-script-tests`, `ci/integration-script-tests` | code | `.dev/logs/integration-script-tests-latest.log` |
| `git-hook-tests` | yes | yes | `local/git-hook-tests`, `ci/git-hook-tests` | code | `.dev/logs/git-hooks-tests-latest.log` |
| `check-report-tests` | yes | yes | `local/check-report-tests`, `ci/check-report-tests` | code | `.dev/logs/check-report-tests-latest.log` |
| `release-script-tests` | yes | yes | `local/release-script-tests`, `ci/release-script-tests` | code | `.dev/logs/release-script-tests-latest.log` |
| `added-checks-time` | yes | no | `local/added-checks-time` | code | `.dev/logs/added-checks-time-latest.log` |
| `flutter-version` | yes | yes | `local/flutter-version`, `ci/flutter-version` | code | `.dev/logs/flutter-version-latest.log` |
| `github-settings` | yes | no | `local/github-settings` | code | `.dev/logs/github-settings-latest.log` |
| `github-releases` | yes | no | `local/github-releases` (reads the releases on GitHub, `scripts/release.sh check`) | code | `.dev/logs/github-releases-latest.log` |
| `integration-device` | yes | no | `local/integration-device` | code | `.dev/logs/integration-device-latest.log` |
| `integration-web` | yes | no | `local/integration-web` (a market service refuses GitHub's runners' region) | code | `.dev/logs/integration-web-latest.log` |
| `session-log` | no | pull requests into develop | `ci/session-log` (develop only) | documents | `.dev/logs/session-log-latest.log` |

`scripts/check.sh --list` prints the items, `scripts/check.sh --only <item>` runs one.

### Continuing where the last session stopped

- When a Claude Code session ends, `.claude/hooks/session_end.py` saves the last interactions, the
  check results and the uncommitted changes in `.dev/session/last_session.md`.
- `docs/SESSION_LOG.md` holds the handoff notes; Claude adds "Done / Status / Next" at the end of
  each piece of work.
- When the project is opened again:
  - VS Code runs the task "Session: show the previous session" (allow automatic tasks the first time);
  - the Claude Code hook gives it the same content and asks it to summarize the previous progress first.
- For the full conversation, use the `claude --resume <id>` listed in `last_session.md`, or choose to
  continue the previous conversation in Claude Code.

## 3. Running on Android

### Emulator (inside WSL)

The Android emulator of the Linux SDK runs inside WSL and shows its window through WSLg, so the app can be debugged on
it like on a phone (the integration tests use it too).

1. Once per machine, run `scripts/emulator.sh --dry-run`. It prints every missing part (emulator package, system
   image, AVD, `libpulse0`, access to `/dev/kvm`) with the command that fixes it, and installs nothing. Apply the
   fixes and run it again until nothing is missing (details in CLAUDE.md, "Running the web build from VS Code").
2. In VS Code, press F5 with "fin_chart: Android emulator (debug)". Its pre-launch
   task "Android: start the emulator and wait" starts the emulator unless one runs and waits for the boot.
3. Without VS Code: `scripts/emulator.sh --wait` starts the emulator and waits, then `flutter run -d emulator`.
   `scripts/emulator.sh --list` lists the AVDs.

The Windows emulator (`scripts/emulator.sh --windows`) is for viewing only, because it listens on Windows'
`127.0.0.1` and WSL's `adb` cannot reach it.

### Real phone

1. Connect the phone, either way:
   - Wireless debugging (Android 11+): on the phone, Developer options → Wireless debugging → "Pair device with
     pairing code", then `scripts/android_device.sh pair <phone IP>:<pairing port> <code>` and
     `scripts/android_device.sh connect <phone IP>:<connection port>`. The address is remembered and reconnected
     by the pre-launch check.
   - USB: attach the phone to WSL through usbipd-win with `scripts/android_device.sh usb [BUSID]`.
2. `scripts/android_device.sh --list` shows the phones `adb` sees, with a fix for `unauthorized`, `no permissions`
   or `offline`.
3. Select the phone in the VS Code status bar, then press F5 with
   "fin_chart: Android device (debug; the phone selected in the status bar)".
   Its pre-launch check stops the launch unless a ready phone is selected.

To build only the APK: `flutter build apk --debug`; the output is
`build/app/outputs/flutter-apk/app-debug.apk`.

## 4. Layout

```
bootstrap.sh          one-time WSL setup
CLAUDE.md             project guide and development workflow for Claude Code
.specify/             Spec Kit: constitution, templates (with project overrides), scripts, git extension
specs/                architecture, feature specifications (NNN-slug/), legacy design documents
docs/SESSION_LOG.md   handoff notes
scripts/              checks: check / check_items / test / analyze / check_language / check_flutter_version /
                      assertion_report / lock_report
                      GitHub: report_checks / verify_pr_checks / github_protection / publish_audit
                      releases: release (docs/RELEASING.md)
                      Android: emulator / android_device
                      integration tests: integration_test / integration_chrome
                      setup and sessions: install_dev_config / speckit_sync / session_show
                      tests of the scripts and git hooks: test_*
dev_config/claude/    Claude Code settings, hooks and skills (installed into .claude/)
dev_config/vscode/    tasks, launch configurations, recommended extensions (installed into .vscode/)
dev_config/git/hooks/ git hooks (used in place through core.hooksPath): pre-commit, pre-push
dev_config/flutter-version  the Flutter version the local machine and GitHub use
.github/workflows/    the GitHub checks: checks.yml (ci/<item>), session-log.yml
lib/  test/           code and tests (architecture in CLAUDE.md and specs/architecture.md)
test/consistency/     tests that compare documents with code (README, check items, integration manifest)
integration_test/     integration tests on the Android emulator and in headless Chrome (real services)
tool/                 development tools: language scan, reply-language and edit-order hooks, reports
```

## 5. Known limitations

- Market data comes from public APIs without keys (Binance, Bybit, Hyperliquid, Coinbase; on-chain values from Coin
  Metrics, holder supply from BGeometrics); a market that is down shows its own error and retry.
- Delta / CVD need the taker buy volume, which only Binance provides; other markets show "—".
- MVRV values and stablecoin flows are published about a day late, so the newest candles usually have none.
- Holder supply comes from BGeometrics without a key, which allows 10 requests an hour and 15 a day per address: the
  app stores the days on the device, asks only for missing days and keeps to 6 requests an hour and 12 a day; ETH values
  are a week late and ETH has no wallet-balance form.
- Stablecoin issuance and redemption are coins created and destroyed on the chains Coin Metrics covers; a USDT issuance
  is the day Tether minted the coins, not necessarily the day the money arrived.
- For development and learning only; not investment advice.
