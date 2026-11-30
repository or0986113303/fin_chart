# Research: README Says WSL Cannot Use an Android Emulator

Feature: `specs/019-fix-readme-emulator/` · Date: 2026-11-30

The Technical Context has no open unknowns; the decisions below settle how README is restructured and how the fix is
verified without a person (Constitution II).

## D1. Section 3: emulator first, phone second

- **Decision**: section 3 becomes "Running on Android" with two subsections. "Emulator (inside WSL)" comes first: the
  Linux SDK's emulator runs inside WSL and shows through WSLg; one-time check `scripts/emulator.sh --dry-run` (prints
  the missing parts and their fixes, installs nothing); start with `scripts/emulator.sh` (`--wait`, `--list`); debug
  with F5 on "fin_chart: Android emulator (debug)", whose pre-launch task "Android: start the emulator and wait"
  starts it. A short note explains that the Windows emulator is for viewing only (`scripts/emulator.sh --windows`):
  it listens on Windows' `127.0.0.1` and WSL's `adb` cannot reach it. "Real phone" comes second:
  `scripts/android_device.sh pair` / `connect` (wireless, address remembered) or `usb` (usbipd-win), then F5 on
  "fin_chart: Android device (debug; the phone selected in the status bar)", whose pre-launch check stops unless a
  ready phone is selected. The APK build line stays.
- **Rationale**: the emulator is the path the project supports on every machine and the one the integration tests
  use (014); the phone path is still valid. Both are described in CLAUDE.md already, so README states the steps and
  points there for details (spec edge case "text duplicated from CLAUDE.md").
- **Alternatives considered**: replacing only the wrong sentence (rejected by the owner's scope answer, and step 3 of
  the old text names a launch configuration that no longer exists); copying the CLAUDE.md paragraph (rejected:
  two copies drift, which is how this bug happened).

## D2. Verification: an automated README test

- **Decision**: add `test/tool/readme_test.dart`, run by `scripts/test.sh` like the other `test/tool/` tests. It
  reads `README.md`, `dev_config/vscode/launch.json`, `dev_config/vscode/tasks.json`, the files of `scripts/` and
  `lib/models/market_source.dart`'s `MarketSource.values`, and checks the rules of
  [contracts/readme.md](contracts/readme.md).
- **Rationale**: Constitution II requires an automated test for every requirement. The mechanical claims of README
  (names, options, the absence of the two wrong statements, the market list) can be checked by reading files, and a
  test also catches the next rename, which is the root cause here: README was never checked against the tools.
  `test/tool/integration_manifest_test.dart` already reads repository documents the same way (paths relative to
  the repository root, where `scripts/test.sh` runs).
- **Alternatives considered**: review only (rejected: Constitution II forbids manual checks as the only
  verification); a shell script in `scripts/check.sh` (rejected: a new script needs its own tests, while a Dart test
  runs in the existing suite and can import `MarketSource`); a general Markdown link checker package (rejected:
  Constitution IV, and it would not know launch configurations or script options).

## D3. Matching rules of the test

- **Decision**:
  - launch configurations: every double-quoted text in README that starts with `fin_chart: ` is the full `name` of a
    configuration in `dev_config/vscode/launch.json` (README uses full names; the old "fin_chart: Android" fails);
  - tasks: every text quoted after the word `task` or `Task` is the full `label` of a task in
    `dev_config/vscode/tasks.json`;
  - scripts: every `scripts/<name>.sh` in README exists; when a word follows it inside the same code span (an
    option such as `--dry-run` or a command such as `pair`), the word is a whole token of that script's usage lines
    (amended in T001, see the legacy-design Decision Log);
  - layout: every `scripts/*.sh` except `_env.sh` is named in README by its base name (`check`, `emulator`, ...), the
    `test_*.sh` family by `test_*`; the folders `lib/`, `test/`, `integration_test/`, `tool/`, `specs/`, `scripts/`,
    `dev_config/` appear;
  - content: rules R1 (the wrong emulator sentence), R7 (the feature keywords and market source names) and R8 (the
    "not implemented" limitation) of [contracts/readme.md](contracts/readme.md), which is the authoritative wording
    of every rule.
- **Rationale**: exact names make a rename fail loudly; the usage text is the scripts' own contract (014 / 005
  contracts), so option checks follow the scripts.
- **Alternatives considered**: parsing JSON with comments (not needed: both files are plain JSON today; if VS Code
  comments are added later the test fails with a parse error, which is a visible signal, not a silent pass).

## D4. Working on the Windows drive

- **Decision**: section 1 keeps the description of `bootstrap.sh` (it copies the project to `~/projects/fin_chart`)
  and adds one sentence: working on the Windows copy under `/mnt/e` also works (the owner does), but builds and tests
  are slower and Dart files must be changed through the editor tools, see CLAUDE.md "Development Workflow" item 6.
- **Rationale**: README must not contradict how the project is actually developed (FR-005 spirit, SC-004) and must
  not change `bootstrap.sh` (spec assumption).
- **Alternatives considered**: telling readers to work on `/mnt/e` (rejected: the WSL file system is faster and is
  what the script sets up); leaving it out (rejected: the owner's setup would contradict README).

## D5. Depth of the feature summary

- **Decision**: one bullet per area, at summary level: watchlist (markets by name, groups, sorting, change since
  00:00 UTC, coin icons), chart (intervals, gestures, live candles), indicators (MA / EMA, Bollinger Bands, volume,
  Delta / CVD, RSI, MACD, MVRV Z, pane order), drawings (horizontal and trend lines, Fibonacci retracements, text
  notes, colours and sizes) with price alerts, languages (Traditional Chinese default, English), and storage on the
  device. Known limitations: public market data without keys, Delta / CVD only where the source gives taker buy
  volume, MVRV values published about a day late, and "not investment advice".
- **Rationale**: matches CLAUDE.md's Roadmap "Done" list; details stay in `specs/`.
- **Alternatives considered**: a per-feature list with spec links (rejected: `specs/README.md` is that index).
