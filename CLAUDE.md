# fin_chart — Project Guide

A Flutter market chart app whose feature set follows the TradingView mobile app (watchlist → chart → indicators).
Target platforms: Android and Web. Development environment: WSL + VS Code (Remote - WSL).

The principles are in `.specify/memory/constitution.md` (Design First, Testability First,
Never Weaken Checks, Minimal Dependencies, Development Workflow). This file holds the operational
details and the architecture conventions; it does not repeat the principles.

## Response Language

- Reply to the user in Traditional Chinese, including explanations, summaries and questions.
  This covers messages between tool calls, questions with choices (question, header, labels, descriptions)
  and Bash command descriptions too.
- Visible thinking is written in Traditional Chinese as well (best effort: hidden thinking cannot be checked;
  readable thinking in English is reported after each step).
- Everything written to a file is English: code, comments, test names, documents, specs, commit
  messages, PR descriptions, script output. Only the conversation with the user is in Chinese.
- Keep code, identifiers, commands, file paths and error messages as-is in replies (do not translate).
- `scripts/check_language.sh` (part of `scripts/check.sh`) rejects CJK text in repository files,
  `lib/` and `test/` included. Dart files are classified by `tool/language_scan.dart` (CJK in a comment,
  in text = string literal content, or in code). The only place where CJK is accepted is the **text** of
  the text resource `lib/l10n/app_strings_zh_hant.dart` (the Traditional Chinese UI texts); its comments
  and code (including `${ }` expressions) stay English. Failures name the file, the line and the kind.
  There is no allow list; adding another text resource or exclusion needs the user's approval
  (Constitution III). Contract: `specs/003-i18n-language-setting/contracts/language-selector.md`.

## Common Commands

| Purpose | Command |
| --- | --- |
| Full check: every local item of `scripts/check_items.sh` (analyzer, tests, timing tests, language check, script tests, budgets, Flutter version pin, GitHub protection, integration tests on the emulator and in headless Chrome), records the results by tree, then the assertion and lock file reports (020); in the pre-commit hook the items follow the kind of change: a commit of `.md` documents only runs `consistency` and `language` and carries the parent tree's successes of the others, any other change runs every item (021) | `scripts/check.sh`, `--only <item>`, `--list` |
| The check item list (where each item runs, what GitHub requires; the single source of the local run, the workflow matrix, the reports and the protection) | `scripts/check_items.sh --list`, `--ci-json`, `--required develop\|main` |
| Tests only (optionally with a path; without one the timing tests `*_perf_test.dart` run after the others, alone with `--concurrency=1`, 018; the check items run the halves with `--no-timing` / `--timing-only`; `--consistency` runs only `test/consistency/`, which `--no-timing` leaves out, 021) | `scripts/test.sh [test/indicators]`, `--consistency` |
| Report the recorded local results of commits to GitHub as `local/<item>` statuses (pre-push does it on every push) | `scripts/report_checks.sh <rev>...`; `--run <rev>` runs every item on a clean checkout first |
| Verify on GitHub what the flow promises for the pull request's pushed heads (started after every push and at session start) | `scripts/verify_pr_checks.sh [--branch <b>]` |
| Branch protection of `develop` and `main` (show, apply, compare: the `github-settings` item) | `scripts/github_protection.sh [--show]`, `--apply`, `--check` |
| Audit a repository before publishing (keys, tokens, passwords, sensitive files, non-noreply addresses) | `scripts/publish_audit.sh [--repo <path\|URL>]` |
| Tests of the check flow scripts (fake gh, throwaway repositories) | `scripts/test_check_report.sh` |
| Releases (030, `docs/RELEASING.md`): the proposal of a merged `develop` → `main` pull request (read only), publishing it on the owner's yes, recording a no, merges without a decision, the read-only `github-releases` check (exit 1 differences, 2 usage, 3 GitHub unreachable, 4 refused, 5 failed after starting, 7 missing tool) | `scripts/release.sh propose <pr> [--version X.Y.Z]`, `publish <pr> [--version X.Y.Z]`, `decline <pr>`, `pending`, `check` |
| Tests of the release script (fake gh / flutter / aapt2 / apksigner, throwaway repositories) | `scripts/test_release.sh` |
| Analyzer only | `scripts/analyze.sh` |
| Auto-fix lints and formatting, then analyze | `scripts/analyze.sh --fix` |
| Language check only | `scripts/check_language.sh` |
| Tests of the language check (throwaway repositories) | `scripts/test_check_language.sh` |
| Start the Android emulator (the Linux SDK's, under WSL shown through WSLg; installs nothing, reports missing parts) | `scripts/emulator.sh [AVD]`, `--wait`, `--list`, `--dry-run`; `--windows` (WSL) opens the Windows emulator for viewing only |
| Tests of the emulator script (fake SDKs) | `scripts/test_emulator.sh` |
| Physical Android device for debugging (list, check, wireless pair / connect, USB attach to WSL through usbipd) | `scripts/android_device.sh --list`, `--check [ID]`, `pair HOST:PORT [CODE]`, `connect HOST:PORT`, `usb [BUSID]` |
| Tests of the device script (fake adb / usbipd) | `scripts/test_android_device.sh` |
| Integration tests on the Android emulator and in headless Chrome (real services; boots the emulator if needed; never uninstalls the app; exit 3 missing parts, 6 over budget, 7 owner data changed) | `scripts/integration_test.sh`, `--device-only`, `--web-only`, `--check`, `--list` |
| Tests of the integration script (fake flutter / adb / emulator / Chrome / chromedriver) and of the git hooks (throwaway repositories) | `scripts/test_integration_test.sh`, `scripts/test_git_hooks.sh` |
| Unit tests of the language scanner | `scripts/test.sh test/tool` |
| Classify CJK in Dart files by hand | `dart tool/language_scan.dart [--text-resource <path>]... <file>...` |
| Assertion report only (changed / removed assertions and added `skip:` since `develop`; always exits 0) | `scripts/assertion_report.sh` |
| Lock file report only (package versions in `pubspec.lock` vs `HEAD`, whether `pubspec.yaml` changed; always exits 0) | `scripts/lock_report.sh` |
| Judge a reply text like the Stop hook (`pass` or `send back`); `--min 10` judges like a command description | `dart tool/reply_language.dart --file <path> [--min <letters>]` |
| Measure the language rules on session transcripts (counts per kind and reason, block ids of send-backs with Han; never text) | `dart tool/reply_language.dart --calibrate ~/.claude/projects/<project>/*.jsonl` |
| Run a language hook by hand (hook JSON on stdin; prints the hook decision or nothing) | `dart tool/reply_language.dart --hook pre-tool` / `--hook post-tool`; no arguments = Stop hook |
| Run the edit order guard by hand (hook JSON on stdin; prints the deny JSON or nothing) / classify saved `dart analyze` output (exit 0 clean, 10 information only, 2 blocking) | `dart tool/edit_guard.dart --hook pre-edit` / `dart tool/edit_guard.dart --analyzer-verdict <file>` |
| Run on Web | `flutter run -d web-server --web-port 8080`, then open http://localhost:8080 in a Windows browser (VS Code: see below) |
| Android APK | `flutter build apk --debug` |
| Show the previous session | `scripts/session_show.sh` |
| Install / mirror the dev settings | `scripts/install_dev_config.sh [-y]` |
| Pull Spec Kit skills into `dev_config/` | `scripts/speckit_sync.sh` |

**Running the web build from VS Code** (`.vscode/launch.json`, source `dev_config/vscode/launch.json`):
- "Web (no debugging, reload-safe)": the default. `noDebug: true`, so a browser reload (F5) reloads normally.
- "Web debug": only when breakpoints are needed. VS Code debugging starts `flutter run --start-paused`, so
  every app start stops before `main()` until the debugger resumes it; **the new instance after a browser
  reload is never resumed and the page stays white with only the loading bar at the top**.
  In this mode use hot restart (Ctrl+Shift+F5, or `R` in the `flutter run` terminal), not a browser reload.
  This is tool behavior that app code cannot fix (`main()` never runs).
- "Android emulator (debug)": `deviceId: "emulator"` (Flutter matches ids by prefix, so it never falls back to the web
  server) with the pre-launch task "Android: start the emulator and wait" (`scripts/emulator.sh --wait`), which starts the
  Linux emulator unless one runs and waits for the boot. Under WSL the Windows emulator is not usable for debugging: it
  listens on Windows' `127.0.0.1` only and WSL uses NAT networking, so WSL's `adb` never sees it.
  One-time setup on a new machine: run `scripts/emulator.sh --dry-run` and apply the fixes it prints (emulator package,
  system image and AVD with `sdkmanager` / `avdmanager`, `sudo apt install libpulse0`, `sudo usermod -aG kvm "$USER"`
  then `wsl --shutdown`).
- "Android device (debug; the phone selected in the status bar)": `deviceId: "${command:flutter.getSelectedDeviceId}"` with the
  pre-launch task "Android: check the selected device" (`scripts/android_device.sh --check <selected id>`), which stops the launch
  unless the status bar selects a ready phone (never the web server or the emulator). Connect the phone first: wireless debugging
  (`scripts/android_device.sh pair` / `connect`, the address is remembered in `.dev/android-device-address` and reconnected by
  `--check`) or USB through usbipd-win (`scripts/android_device.sh usb`). `dart.flutterSelectDeviceWhenConnected` selects a phone
  when it connects. The emulator and the phone are separate configurations because only the emulator has a fixed id prefix.

All test, analyzer and language check output is saved in `.dev/logs/`:
`test-latest.log`, `analyze-latest.log`, `language-latest.log`, `language-check-tests-latest.log`, `emulator-tests-latest.log`,
`android-device-tests-latest.log`,
`assertions-latest.log`, `lock-latest.log`, `emulator-latest.log` (output of the last emulator started by `scripts/emulator.sh`),
`integration-script-tests-latest.log`, `git-hooks-tests-latest.log`, `integration-latest.log` (both runs of `scripts/integration_test.sh`,
with `integration-latest.status` and a timestamped copy), `integration-chromedriver.log`, plus
`*-latest.status` (with the exit code) for tests and the analyzer. Since 020 every check item has its log
(`<item>-latest.log` as `scripts/check_items.sh --list` names it, e.g. `test-timing-latest.log`, `check-report-tests-latest.log`,
`integration-device-latest.log`, `integration-web-latest.log`, `consistency-latest.log` since 021,
`release-script-tests-latest.log` and `github-releases-latest.log` since 030), and `report-latest.{log,status}` / `verify-latest.{log,status}`
hold the last report to GitHub and the last verification. The recorded results are in `.dev/checks/<tree>.tsv`
(with `pushes.tsv` and `verified.tsv`).

## Spec-Driven Workflow (GitHub Spec Kit)

Spec Kit 1.4.3 is installed (`specify` CLI from `uv tool install specify-cli==<version>`; the version is
in `dev_config/speckit-version`) with the Claude integration (skills) and the `git` extension.

| Step | Skill | Output |
| --- | --- | --- |
| 1. Specify (start on `develop`) | `/speckit-specify <description>` | branch `NNN-slug`, `specs/NNN-slug/spec.md` |
| 2. Clarify (when the spec is ambiguous) | `/speckit-clarify` | answers recorded in `spec.md` |
| 3. Plan | `/speckit-plan` | `plan.md` (with **Design Delta**), `research.md`, `data-model.md`, `quickstart.md`, `contracts/` |
| 4. Dual design documents | write by hand | `legacy-design.md`, `format-comparison.md` (see below) |
| 5. Confirm | summarize the design to the user and wait | — |
| 6. Tasks | `/speckit-tasks` | `tasks.md` |
| 7. Consistency | `/speckit-analyze` | report; fix the documents until it is clean |
| 8. Implement | `/speckit-implement` | code and tests, `scripts/check.sh` after every phase |
| Optional | `/speckit-checklist`, `/speckit-converge`, `/speckit-constitution` | quality checklists, remaining work, constitution amendments |

- **Every change goes through `/speckit-specify`**, bug fixes included (a short spec with reproduction
  steps and acceptance criteria). Run it on an up-to-date `develop`: the `git` extension creates the
  branch from the current `HEAD`. Auto-commit of the extension stays disabled
  (`.specify/extensions/git/git-config.yml`); commit when the user asks.
- **Design Delta**: `plan.md` compares the plan with `specs/architecture.md` and the related
  `specs/NNN-*/` and `specs/legacy/` documents (components, flows, classes, stored data → files and
  classes added / changed / removed, conflicts, whether `architecture.md` must change).
- **Dual design documents** (Constitution "Dual Design Documents", v1.1.0, adopted permanently on 2026-11-23
  after the transition period of `002`–`004` and `005`): every feature, bug fixes included, also gets
  `legacy-design.md` (from `.specify/templates/overrides/legacy-design-template.md`;
  background, at least two options, component / flow / class Mermaid diagrams), written from the spec
  without copying `plan.md`, and `format-comparison.md` (from `format-comparison-template.md`), which
  records how the two formats differ and, after implementation, which predicted the actual changes better.
  Spec Kit documents are authoritative for implementation. A bug fix may keep both short; dropping the
  requirement is a constitution amendment.
- **Templates**: Spec Kit resolves `.specify/templates/overrides/` first. `plan-template.md` and
  `tasks-template.md` there are copies of the 1.4.3 built-ins extended for this project; after a Spec Kit
  upgrade, merge upstream template changes into them by hand. Do not edit `.claude/skills/speckit-*` or the
  built-in templates: upgrades regenerate them.
- **Documents**: `specs/architecture.md` describes the whole of `develop`; update it on the same branch when a
  feature changes what it describes. Add each feature to the index in `specs/README.md`.
  `specs/legacy/` holds the design documents written before Spec Kit (unnumbered, ignored by the numbering).
- Mermaid labels with parentheses or symbols go in double quotes (e.g. `A["ChartScreen (screen)"]`);
  generics in `classDiagram` are written `List~double~`. Preview needs the VS Code extension
  "Markdown Preview Mermaid Support".

## Development Workflow (every change)

0. Complete the spec-driven steps above up to the user's confirmation.
1. **Tests first**: new logic (indicator calculations, parsing, state changes) comes with unit tests in `test/`.
2. **Run `scripts/check.sh`**; do not judge correctness by reading alone. A task or step that says to run it is done
   only after its own run, even when an earlier run passed and nothing seems to have changed.
   Reason: the state changes between tasks; in 003 (T002) a step was marked done on the strength of an earlier run.
   Since 020 it includes the integration tests (several minutes, the emulator and the real services); a commit's
   pre-commit run counts as the run of the task it commits. Run it in the background (it can exceed 10 minutes) and
   change no file until it ends: the hook checks the working tree.
3. **On failure read the logs**: the full `.dev/logs/analyze-latest.log`, `.dev/logs/test-latest.log` or
   `.dev/logs/language-latest.log`; explain the root cause and propose the fix before changing code.
4. **Rerun `scripts/check.sh` after the fix**, repeating 3–4 until the analyzer reports zero issues and all tests
   and the language check pass. After three rounds on the same problem, stop and tell the user what was tried
   and where it is stuck.
5. **Never weaken checks to pass** (Constitution III): no deleting or skipping failing tests, loosening
   assertions, `// ignore:`, editing `analysis_options.yaml`, or widening the language check exclusions or
   adding text resources without the user's approval.
6. **Change `.dart` files only with the Edit / Write tools**, never with Bash (`sed`, heredocs, Python and so on).
   Reason: the project is on `/mnt/e` (a 9p mount); the VS Code Dart analysis server does not see changes written by
   Bash, keeps the old content, shows non-existent errors in the Problems panel and F5 reports them as build errors.
   The PostToolUse hook below also only runs for Edit / Write, so files changed by Bash skip the immediate analysis.
   Split large changes into several Edits, or rewrite the whole file with Write.
   **One Edit or Write per Dart file per message** (010): never send two changes of the same `.dart` file in one message
   (parallel tool calls); the `PreToolUse` hook `pre_edit_guard.sh` refuses the second one. An import or definition goes
   in its own edit, sent first; the edit that uses it follows in a later message, after the analyzer result. A small file
   whose change spans distant places may be rewritten with one Write instead.
   **Errors are fixed before the next edit**: the post-edit hook blocks on every error and warning, except the five
   "not used yet" warnings `unused_import`, `unused_element`, `unused_field`, `unused_local_variable`,
   `unused_element_parameter`, which it passes on as information (expected for one step, until the next edit uses the
   definition). `scripts/check.sh` still fails on them, so every definition must end up used.
   Reason: in 003, edits continued past expected hook errors, so real errors were hidden among them; in 008 and 009
   about a dozen edits sent the use ahead of its import or definition in one message, also after the rule was agreed.
   If the Problems panel disagrees with `scripts/analyze.sh`, ask the user to run "Dart: Restart Analysis Server".

(The hooks below are active after `scripts/install_dev_config.sh` has run; without them, run `scripts/check.sh` after
every change yourself and `scripts/session_show.sh` at the start.)

Before every Edit / Write of a `.dart` file, `pre_edit_guard.sh` (`tool/edit_guard.dart --hook pre-edit`, contract
`specs/010-dart-edit-order-guard/contracts/edit-guard.md`) refuses it when an earlier Edit / Write of the same message (same
`message.id` in the transcript) changes the same file; unreadable input passes, and sub-agent calls are not checked.
After every Edit / Write of a `.dart` file, a hook formats it and runs `dart analyze` on it;
errors or warnings are reported back immediately. Fix them before continuing; only the five "not used yet" warnings
of item 6 come back as information (`tool/edit_guard.dart --analyzer-verdict`).

Four hooks guard the reply language (`004-dev-guardrails` and `006-reply-language-guards`, contracts
`specs/004-dev-guardrails/contracts/guardrails.md` and `specs/006-reply-language-guards/contracts/guardrails.md`). All judge
prose the same way (code, paths and identifiers removed) through `tool/reply_language.dart`: sent back as Japanese when it has
any kana letter (016); as English when it has no Han ideograph and at least 30 Latin letters, 10 for a command description; as
mostly English when it has Han ideographs but its Latin letters reach that minimum, are at least 5 times the Han ideographs and
include at least 3 English function words (016, calibrated on the session transcripts; quote Chinese or Japanese words inside
an English-looking sentence in backticks). The texts name Japanese or mostly English; English cases keep the 004 / 006 texts:
- `UserPromptSubmit` (`prompt_language_reminder.sh`) adds a one-line reminder of "Response Language" to every turn.
- `PreToolUse` for `AskUserQuestion|Bash` (`pre_tool_language.sh`, `--hook pre-tool`): an English question with choices or Bash
  `description` is denied once, so it is asked or run again in Traditional Chinese; the same input again passes.
- `PostToolUse` for every tool (`post_tool_language.sh`, `--hook post-tool`): English text, and readable English thinking, written
  since the last step is reported back once (from the transcript, read incrementally; offset and denied inputs per session in
  `.dev/hooks/<session_id>.json`).
- `Stop` (`stop_reply_language.sh`): judges every text of the turn from the transcript (the final reply alone when the transcript
  cannot be read) and sends the turn back once: with the 004 reason when only the final reply is English, otherwise quoting the
  English messages to be restated. Thinking is never judged here.
A turn already sent back, unreadable input or a missing `dart` always passes, so the hooks never block the session.
Sub-agent reports (sidechain lines) are not checked.

`scripts/check.sh` ends with the assertion report (`scripts/assertion_report.sh` → `tool/assertion_report.dart`): assertions and
test cases under `test/` changed or removed since the branch forked from `develop`, and added `skip:` markers, with the old
content. It is for review only and never changes the result; whether an item weakens a check is the owner's judgment.

## Git Branches

The repository is public on GitHub (`origin`, default branch `develop`) since 020; the earlier private one is
`fin_chart-archive` (`docs/history-rewrite.md`). Commits use the owner's GitHub noreply address (`git config user.email`);
GitHub refuses pushes that expose the personal one.

- `develop`: the default branch for daily work. `main`: stable versions only. Both are **protected**
  (`scripts/github_protection.sh`, contract P1–P3 of 020): changes only through pull requests, merged on GitHub when every
  required check is green (every `local/<item>` and `ci/<item>` that `scripts/check_items.sh --required` names), admins
  included; no direct pushes, no force pushes. The `github-settings` item compares GitHub's protection with the plan on
  every commit (GitHub unreachable: "not verified", the check stays missing on GitHub).
- Work branches are created by `/speckit-specify` from `develop` and named **`NNN-slug`**
  (e.g. `002-english-source-text`): `NNN` is the next free number shared with `specs/NNN-slug/`, `slug` is short
  lowercase kebab-case English. Features and fixes use the same scheme.
- **Merging a branch into `develop`**: push it, open a pull request (`gh pr create --base develop`), bring it up to date
  with `develop` when `develop` moved (`git merge develop` on the branch; `develop` requires it), and merge on GitHub
  (`gh pr merge --merge`) once every required check is green; then `git pull --ff-only` on `develop` locally (the same
  after a release merge on `main`): it moves the branch to GitHub's merge commit with no commit and no check run. Never
  merge into `develop` or `main` locally and push: protection refuses it.
- **Write a handoff note before the merge**: add a section to `docs/SESSION_LOG.md` on the branch (format in "Session
  Log") and commit it on that branch. The note covers all the work of the branch; "Status" states the check results and
  the pull request's state. Enforced on GitHub by `ci/session-log` (`.github/workflows/session-log.yml`,
  `check_session_log.sh --base --head`): a pull request into `develop` cannot be merged until the branch changed
  `docs/SESSION_LOG.md` since it forked.
- **Releases**: a pull request from `develop` into `main` (no handoff note of its own; `main` is not strict). `develop`
  does not follow `main` afterwards: the two differ by `main`'s merge commits, whose trees are earlier `develop` trees
  (020 research D8; `sync_develop.sh` and the post-merge / post-commit hooks were removed).
- **Release decision after every merge into `main`** (030, `docs/RELEASING.md`, contract
  `specs/030-release-tag-versioning/contracts/release-flow.md` R1): right after merging a `develop` → `main` pull
  request on GitHub, run `scripts/release.sh propose <pr>` (read only) and ask the owner with `AskUserQuestion`:
  publish the proposed version, publish another version (the owner types it), or no release; show version, build,
  kind, the features and the asset name. Yes → `scripts/release.sh publish <pr> [--version X.Y.Z]` (builds the
  debug-signed APK from the merge commit, publishes the tag and the GitHub release through a draft, comments the
  decision); no → `scripts/release.sh decline <pr>`. Never release without the owner's yes for that merge, and never
  ask for merges into `develop`. A merge without a decision is listed at session start ("Release decision pending
  for #N"): ask the owner then; only the newest pending merge may be published, older ones only declined.
- **Automatic checks**: `dev_config/git/hooks/pre-commit` runs `scripts/check.sh` (every local item, integration tests
  included) for every commit and merge, cancels the commit when an item fails, and records the results under the
  committed tree (it hands the tree over and runs the checks without git's repository variables, so `git commit -a` is
  safe). Since 021 it also hands over the parent tree (`HEAD^{tree}`): a commit that changes only `.md` documents runs
  the items whose `changes` include documents (`consistency`, `language`) and carries the parent tree's recorded
  successes of the others (`skipped: documents only; passed on parent tree <tree>`); a commit that changes code runs
  every item; when the kind cannot be trusted (first commit, untracked files, a working tree other than the committed
  tree) every item runs. GitHub's `ci/<item>` jobs always run every item. `pre-push` starts `scripts/report_checks.sh` in the background, which posts the results as `local/<item>` once
  GitHub has the commit and then starts the verifier; a push is never blocked by it. A commit without recorded results
  (a rebase, a commit with other changes left out) gets them with `scripts/report_checks.sh --run HEAD`.
  Enabled by `scripts/install_dev_config.sh` (`git config core.hooksPath dev_config/git/hooks`; it also sets
  `pull.ff only` and removes the forced merge commits on `develop` / `main` that earlier versions set, 031); every hook must be
  executable in git (`git update-index --chmod=+x`: the repository is on a mount with `core.fileMode false`).
  There is no variable that skips a step.
- Commit messages are English.
- **Never skip the checks with `git commit --no-verify` or `-n`**, nor the protection (Constitution III); ask the user
  first if truly necessary.

## Session Log (continue from the previous session every time)

- **At the start**: the SessionStart hook shows the last section of `docs/SESSION_LOG.md`,
  `.dev/session/last_session.md` (interaction excerpt from the last close) and the latest check results.
  Summarize the previous progress and open items for the user before starting.
- **Before finishing** (when the user wraps up, or a piece of work is complete): add a section at the end of
  `docs/SESSION_LOG.md`, titled with the date and topic, always with three items: **Done**, **Status**
  (including whether the checks pass) and **Next**.
- **Before merging a branch into `develop`**: the same handoff note must be committed on the branch (see "Git Branches";
  `ci/session-log` requires it). When the user asks for a merge and the branch has no note yet, write and commit it first,
  push, and merge the pull request on GitHub once every required check is green.
- The interaction excerpt is saved automatically by the SessionEnd hook.
  For the full conversation, use the `claude --resume <id>` listed in `last_session.md`.

## Architecture

```
lib/
  main.dart                      entry point: AppState.load(), then starts the app with BinanceRepository (repository) plus markets:
                                 BybitRepository('spot' / 'linear'), HyperliquidRepository(spot / perpetual), CoinbaseRepository (018),
                                 CoinMetricsRepository, BGeometricsRepository (029) and JsDelivrCoinIconRepository
  app.dart                       FinChartApp: MaterialApp, dark M3 theme (seed 0xFF2962FF); builds pages and the initial stack from AppRoute;
                                 MarketHub of repository (Binance spot) + markets, passed to every screen and feed (018);
                                 rebuilt through ListenableBuilder(state) with locale = appLocale(state.language) and AppStrings + Material delegates;
                                 owns AlertMonitor, the app-wide MvrvFeed and StablecoinFeed (024) (both from the optional onChain repository) and
                                 HoldersFeed (029, from the optional holders repository),
                                 passed to ChartScreen, and the
                                 app-wide CoinIconFeed (from the optional coinIcons repository; none = badges only), passed to the watchlist (and
                                 its search) and ChartScreen; addAppLicenses() registers the web3icons MIT notice once per run (017);
                                 appVersion (030, default appVersionDefine; tests inject it) parsed and passed to the watchlist
  l10n/app_strings.dart          abstract AppStrings (every user-visible text), paneName() / cvdLabel() / marketKind() / errorText(),
                                 marketName(Market) / titleOf(key) (018), of(context), forLanguage(),
                                 delegate, appLocale() (zh + script Hant, en)
  l10n/app_strings_zh_hant.dart  AppStringsZhHant, the default; the text resource: the only file whose string literals may contain CJK
  l10n/app_strings_en.dart       AppStringsEn
  routing/app_routes.dart        AppRoute (sealed): HomeRoute `/`, ChartRoute(listing key) `/chart/<SYMBOL>?interval=<iv>` (Binance spot) or
                                 `/chart/<market id>/<URI-encoded symbol>?interval=<iv>` (018), AlertsRoute `/alerts`; parse() / location (invalid → home).
                                 On the web the URL is the route name, so a reload restores the page; ChartRoute.intervals lists the intervals
  models/app_language.dart       AppLanguage (zhHant / en): tag (`zh-Hant` / `en`, the stored value), defaultLanguage zhHant, fromTag()
  models/candle.dart             candle (OHLCV + takerBuyVolume, the taker buy volume, nullable), Candle.fromBinance()
  models/indicator_config.dart   moving average settings (MaType sma/ema, period 2–999, ARGB color, palette)
  models/macd_config.dart        MACD settings (enabled, fast/slow/signal, isValid)
  models/rsi_config.dart         RSI settings (enabled, period 2–999, default 14; overbought 70 / oversold 30)
  models/volume_config.dart      volume settings (enabled, moving average period 2–999, default 20)
  models/bollinger_config.dart   Bollinger Bands settings (enabled, period 2–999 default 20, multiplier 0.1–10 default 2)
  models/delta_config.dart       volume Delta settings (enabled)
  models/cvd_config.dart         cumulative volume Delta (CVD) settings (enabled, reset: CvdReset none/daily/weekly, UTC)
  models/mvrv_config.dart        MVRV Z-Score settings (enabled; upperZone 7 and mvrvUpperZoneAsset `btc`, colour, label `MVRV Z`)
  models/mvrv_day.dart           MvrvDay (UTC day, market value, realized value = market value / MVRV) and baseAssetOf(symbol) (longest known
                                 quote suffix removed, lower case; null without one), pure
  models/stablecoin.dart         Stablecoin (usdt / usdc: Coin Metrics asset, symbol, colour; fromAsset()), StablecoinSupplyRow (UTC day, created
                                 IssTotNtv, supply SplyCur), StablecoinFlow (issued, redeemed, net), StablecoinSeries (per coin, UTC day → flow),
                                 stablecoinFlows(rows): issued = created, redeemed = max(0, created − supply change), no flow on the first day or
                                 after a gap, pure (024)
  models/stablecoin_config.dart  StablecoinConfig (enabled, form: StablecoinForm issuedRedeemed / net), versioned JSON part of IndicatorSetup (024)
  models/holder_supply.dart      HolderForm (holdingTime / holdingAmount, groups), HolderCoin (btc / eth: fromAsset(), supports(): ETH holding time
                                 only), HolderGroup (label, colour), HolderDay (UTC day, one value per group), HolderSeries (ascending, merge(),
                                 latest, versioned JSON), pure (029)
  models/holder_supply_config.dart  HolderSupplyConfig (enabled, form), versioned JSON part of IndicatorSetup (029)
  models/moon_phase.dart         MoonPhase (newMoon / fullMoon), MoonPhaseEvent (phase, UTC time), moonPhaseEvents(from, to) (from ≤ time < to),
                                 moonPhaseIn(start, end), moonPhaseMoment(k) (Meeus, Astronomical Algorithms ch. 49, minus ΔT),
                                 deltaTSeconds() (Espenak-Meeus 2005-2050, clamped), pure, no network (023)
  models/date_period.dart        DatePeriod (day / week / month / year), datePeriodFor(interval) (up to 1 h → day, below 1 d → week, below 1 w →
                                 month, else year), periodStarts(from, to, period) (UTC starts with from ≤ t < to, weeks from Monday, months and
                                 years by calendar arithmetic), pure (025)
  models/pane_heights.dart       PaneHeights (028: app-wide share of the plot height per sub-pane kind the user resized, never price; limits
                                 priceMin 30 % / priceMax 90 % / subMin 8 % / subMax 50 %, isValid, withShown(), versioned JSON, bad entries
                                 dropped), subPaneShare() / defaultSubShare() (the rule before 028: 30 % for one sub-pane, 50 % for two or more,
                                 equal), resolveSubShares(kinds, heights) (stored or default, clamped; above 70 % the part over 8 % scaled; one
                                 sub-pane raised to 10 %), resizeBorder(shares, isPrice, border, delta) (two neighbours, within limits), pure
  models/pane_order.dart         ChartPane (price / volume / delta / rsi / macd / mvrv / stablecoins / holders) vertical order; parsePaneOrder(), movePane(); names via AppStrings.paneName()
  models/indicator_setup.dart    IndicatorSetup: all indicator settings of one symbol (moving averages, Bollinger, volume, Delta, CVD, RSI, MACD,
                                 MVRV Z, stablecoins (024), holders (029), pane order), immutable, copyWith(), versioned JSON (`"v": 1`; missing parts take defaults, unreadable → null)
  models/remembered_view.dart    ChartKey (symbol + interval, storageKey `view.<SYMBOL>.<interval>`) and RememberedView (visible, lastTime = start time
                                 of the last candle in view or null at the newest candle, rightGap = empty area), versioned JSON
  models/day_open.dart           DayOpen (open, start = 00:00 UTC; isFor(now)) and dayChangePercent(price, open), pure
  models/list_sort.dart          SortKey (name / price / change), ListSort (manual or key + descending; storage form `manual`, `change-desc`, ...),
                                 sortSymbols(manual, sort, prices, changes): stable, names (the listing's symbol) ignoring case, missing values last, pure
  models/watch_group.dart        ListId (ListId.all or ListId.group(id); storage form `all` / `g<n>`), WatchGroup (id `g<n>`, name, symbols = its manual
                                 order), GroupNameError, validateGroupName() (trimmed, empty / > 40 / duplicate ignoring case), nextGroupId(), pure
  models/drawing.dart            ChartPoint (UTC moment + price), sealed Drawing (id, alert getter): sealed LineDrawing (owns the optional Alert,
                                 withAlert()) ← HorizontalLine (snapped price) / TrendLine (a.time ≤ b.time, equal times invalid); FibRetracement
                                 (first / second kept in the order set, levels of fibRatios, non-positive left out, equal times invalid) and TextNote
                                 (at, text: trimmed, ≤ TextNote.maxLength 100 user-perceived characters via package:characters, withText()), never an
                                 alert; VerticalLine (026: time UTC, no price, never an alert, always valid, moveBy() moves the time only);
                                 id `d<n>` (nextDrawingId(), gaps not reused), moveBy() / withEnd() (a line's alert side is decided anew),
                                 JSON types hline / trend / fib / text / vline (`t` UTC ms; unreadable alert dropped, line kept), pure;
                                 DrawingKind (= JSON type) and DrawingStyle (013: color from drawingColors = drawing blue + IndicatorConfig.palette,
                                 size step 0–3 → lineWidths 1.2 / 2 / 3 / 4 or noteFontSizes 10 / 12 / 14 / 18; defaultFor(kind), lines size 0, notes
                                 size 1); Drawing.kind / style / withStyle(); JSON "style" only when not the kind's default, unreadable parts default
  models/alert.dart              Alert (AlertRepeat once / everyTime, AlertState waiting / triggered / off, AlertSide watching, lastFired, quietPeriod 60 s),
                                 alertLevel(LineDrawing, at) (trend: along the line, null before its start), evaluateAlert() (side from the first price
                                 off the level; rising ≥, falling ≤), pure
  models/market_source.dart      MarketSource (binance / bybit / hyperliquid / coinbase: id, displayName shown as is, iconAsset), MarketKind (spot /
                                 perpetual), coinOf() (= baseAssetOf() upper case), badgeLetters(key) (3 user-perceived characters of the coin or
                                 the symbol), badgeColor() (IndicatorConfig.palette by fnv1a32(), web-safe), pure (017, 018)
  models/listing.dart            Market (binanceSpot / bybitSpot / bybitPerpetual / hyperliquidSpot / hyperliquidPerpetual / coinbaseSpot: id, source,
                                 kind, fromId()) and Listing (market + source symbol; of() checks the market's symbol pattern, Binance trimmed and
                                 upper-cased, the others kept as the source names them; key = the bare symbol for Binance spot, else
                                 `<market id>:<symbol>`; parse(key); coin per market: Bybit quote suffixes, Hyperliquid name / base token,
                                 Coinbase before `-`), iconCoinOf(key), pure (018)
  indicators/moving_average.dart sma() / ema() / movingAverage(), pure functions
  indicators/macd.dart           macd() → MacdResult (macd / signal / histogram), pure function
  indicators/rsi.dart            rsi(): Wilder smoothing, values from index `period`, 50 when there is no change, pure function
  indicators/bollinger.dart      bollinger() → BollingerResult (middle / upper / lower), population standard deviation, pure function
  indicators/volume_delta.dart   volumeDelta() (2·taker buy volume − volume), cumulativeDelta() (running sum, drawn as a line),
                                 reset per UTC day / week by CvdReset; estimated from candle-level taker buy volume, not a per-trade footprint
  indicators/mvrv.dart           mvrvZScore(days) (Welford: σ of the market value over every day up to each day; σ = 0 left out) → Map UTC day → Z,
                                 mvrvForCandles() (UTC day per candle up to 1 day, latest published day of the 7 days for 1w), mvrvLatest(),
                                 mvrvAxisRange() (visible values and 0, 8 % padding), pure
  indicators/stablecoin_flows.dart  stablecoinForCandles() (per coin a List<StablecoinFlow?> as long as the candles: the flow of the candle's UTC
                                 day up to 1 day, the sum of the published days of the week for 1w), stablecoinLatest() (latest day every coin
                                 has), stablecoinBars() (stacked segments of one candle, USDT first: issuance up, redemption down, or the net),
                                 stablecoinAxisRange() (stacked extremes of the visible candles and 0, 8 % padding), pure (024)
  indicators/holder_supply.dart  holderSupplyForCandles() (the candle's UTC day up to 1 day, the newest day of the week for 1w), holderAxisRange()
                                 (visible values, 8 % padding), pure (029)
  data/market_repository.dart    market data interface (fetchCandles / fetchPrices / fetchDayOpens, watchCandles / watchPrices → Stream<LiveEvent<T>>) + live types
                                 (LiveStatus, sealed LiveEvent: LiveUpdate / LiveStatusChanged / LiveResumed, CandleUpdate, PriceUpdate)
                                 + MarketDataException (.network(detail) / .status(code, detail): kind, detail, statusCode; no UI text;
                                 isRejection (400 / 404 / a 200 that says so) and telling(first, next): an outage wins over a rejection, 018)
  data/market_hub.dart           MarketHub (one MarketRepository per Market; repositoryOf() gives an UnavailableMarketRepository for a market not
                                 offered: every fetch a network error, empty streams), markets (018)
  data/binance_repository.dart   Binance implementation; parseKlines() / parsePrices() / parseDayOpens() are testable top-level functions; watch* build a
                                 LiveConnection over binanceStreamUri(); fetchDayOpens(): ticker/tradingDay in chunks of 100, a rejected chunk asked
                                 again symbol by symbol; opaqueRejections (default kIsWeb, 015): a chunk's network error
                                 counts as a rejection once a request succeeded or /api/v3/ping does; optional streamBaseUrl
                                 and connect (tests)
  data/binance_stream.dart       binanceStreamUri() (combined streams, symbol part lower case), parseKlineMessage(), parseMiniTickerMessage() (null = skipped)
  data/bybit_repository.dart     BybitRepository(category 'spot' / 'linear') (018): /v5/market tickers (catalog and prices; dated futures left out),
                                 kline (newest first, reversed; no taker buy volume), day opens = kline D limit 1 per symbol (4 at once); a 200 with
                                 retCode ≠ 0 is a rejection; live on /v5/public/<category>, one topic per subscribe message, ping every 20 s
  data/bybit_stream.dart         bybitTickerTopic() / bybitKlineTopic() / bybitSubscribe() / bybitPing, parseBybitTickerMessage() (linear deltas without
                                 lastPrice skipped), parseBybitKlineMessage() (018)
  data/hyperliquid_repository.dart  HyperliquidRepository(MarketKind) (018): POST /info meta / spotMeta (HyperliquidCatalog: spot `BASE/QUOTE` of token
                                 names ↔ API coin `@107`, loaded once per run), allMids (mid prices), candleSnapshot (candles, day opens 2 at once);
                                 live on /ws: allMids + candle, only catalog coins (an unknown coin breaks later subscriptions), the catalog loaded
                                 before subscribing (a failure = a failed connect), ping every 30 s
  data/hyperliquid_stream.dart   hyperliquidAllMidsSubscription / hyperliquidCandleSubscription() / hyperliquidPing, hyperliquidCandle(),
                                 hyperliquidMids(), parseHyperliquidMidsMessage() and the candle message parser (018); the info answers are parsed by
                                 parseHyperliquidPerpCatalog() / parseHyperliquidSpotCatalog() / parseHyperliquidMids() / parseHyperliquidCandles()
                                 in hyperliquid_repository.dart
  data/coinbase_repository.dart  CoinbaseRepository (018): REST on the Exchange API (api.exchange.coinbase.com, CORS *): products (online, tradable) +
                                 products/stats (`last`), candles in 300-candle windows (at most 5 at once), 15m / 1h / 1d native, 4h / 1w built by
                                 aggregateCandles() from 1h / 1d (weeks from Monday); day opens 4 at once; live on the Advanced Trade WebSocket:
                                 ticker, market_trades and heartbeats; watchCandles() folds trades into a REST seed and refetches a closed candle
  data/coinbase_stream.dart      coinbaseSubscribe() / coinbaseHeartbeats, parseCoinbaseTickerMessage(), parseCoinbaseTradeMessage() (the
                                 snapshot left out) (018)
  data/trade_candle.dart         Trade, periodStart(time, interval) (weeks from Monday 00:00 UTC), foldTrade(newest, trade, interval), pure (018)
  data/live_connection.dart      LiveSocket (send(), 018), connectWebSocket() (package:web_socket), LiveConnection<T>: reconnect waits 1, 2, 4, 8, 16, 30 s (back to 1 s
                                 after a message), connection silent for 60 s replaced quietly, LiveResumed after every connect but the first;
                                 optional subscribe (messages sent after every connect; a failure = a failed connect) and keepAlive (018)
  data/candle_merge.dart         mergeCandle() (same start time → replace newest, later → append, earlier → null) / mergeCandles(), pure
  data/onchain_repository.dart   OnChainRepository: fetchMvrvAssets() (catalog of asset ids) / fetchMvrvDays(asset) (whole daily history) /
                                 fetchStablecoinDays() (StablecoinSeries of usdt and usdc, 024)
  data/coin_metrics_repository.dart  CoinMetricsRepository (Coin Metrics Community API, no key): parseMvrvAssets() / parseMvrvDays() /
                                 parseStablecoinDays() (024: IssTotNtv and SplyCur rows per coin) top-level,
                                 follows next_page_url only on its own service, at most 10 pages; errors as MarketDataException
  data/holder_supply_repository.dart  HolderSupplyRepository: fetchDays(coin, form, {from}) and requestCount(coin, form) (029)
  data/bgeometrics_repository.dart  BGeometricsRepository (029, keyless api.bitcoin-data.com/v1): hodl-waves-supply (BTC by holding time),
                                 six coins-addr-* series (BTC by balance, 6 requests), eth-active-1y × eth-supply (ETH, 2 requests), one after
                                 another, `?startday=` for refreshes; parseHodlWaves() / parseSingleSeries() / combineBalanceBands() /
                                 combineEthHoldingTime() top-level; a 429 → MarketDataException.status(429, rateLimitDetail())
  data/coin_icon_repository.dart  CoinIconRepository (fetchIcon(coin) → SVG or null) and JsDelivrCoinIconRepository (web3icons 4.0.61 "background"
                                 token modules on jsDelivr; 404 = no icon; errors as MarketDataException; covered by the integration group icons);
                                 svgFromModule() (the single-quoted SVG of `var X = '...'` + `export { X as default }`, nothing else) and isSvg(),
                                 pure top-level (017)
  data/alert_notifier.dart       NotificationPermission, AlertNotifier (permission / requestPermission / show(title, body, channelName)),
                                 UnsupportedAlertNotifier, platformAlertNotifier() via the _io / _web selectors (conditional import)
  data/alert_notifier_plugin.dart  PluginAlertNotifier: flutter_local_notifications on Android (channel `price_alerts`) and the web (its service
                                 worker), channelId (default `price_alerts`); not reachable by flutter test, covered by the
                                 integration groups notifier-device / notifier-web (014)
  data/settings_store.dart       SharedPreferences: watchlist, language (tag string), defaultSetup / setup.<SYMBOL> (IndicatorSetup JSON),
                                 view.<SYMBOL>.<interval> (RememberedView JSON), removeViews(), groups / listSorts (versioned JSON), shownList,
                                 drawings.<SYMBOL> (versioned JSON, alert inside, empty list removes the key), drawingStyles (versioned JSON,
                                 the remembered style per drawing kind, 013); moonPhases (bool, 023); dateLines (bool, 025); paneHeights (versioned JSON, 028); holders.<coin>.<form> (HolderSeries JSON) / holdersRequests
                                 (request times) / holdersAttempts (last try per series, 029); coinIcon.<COIN> / coinIconMisses (017, versioned JSON; the saves
                                 return false instead of throwing, e.g. a full web storage; optional preferences function for tests);
                                 the legacy keys indicators / macd / ... / paneOrder
                                 are only read (loadLegacySetup(), while defaultSetup is absent), never written
  state/app_state.dart           ChangeNotifier; every `symbol` parameter and stored symbol is a listing key (018): watchlist (= manual order of "All"),
                                 groups, one ListSort per list, shownList (symbolsOf(), sortOf(), moveSymbol(), setSort(), group mutators,
                                 addSymbol(key, {groupId}): Listing.parse(), stores listing.key), language, moonPhases / setMoonPhases()
                                 (app-wide, outside every setup, 023), dateLines / setDateLines() (the same, 025), paneHeights / setPaneHeights()
                                 (the same, 028; invalid → false), defaultSetup, one IndicatorSetup
                                 per symbol (setupFor(), openSymbol() copies the default on first open), one RememberedView per chart (viewFor() /
                                 saveView(), never notifies), resetSymbol(), makeDefault(); drawings per symbol (drawingsFor(), add / update /
                                 removeDrawing()) and their alerts (alertDrawings, setAlert(), deleteAlert(), updateAlert(): notifies only on a state
                                 change); drawing styles (013: drawingStyleFor(kind), applied by addDrawing(); setDrawingStyle() restyles and
                                 remembers the style for the kind); saved on change
  state/alert_monitor.dart       AlertMonitor (owned by FinChartApp, takes the hub): one watchPrices() per market for the source symbols of its listings
                                 with a waiting alert (only a market whose set changed resubscribes), also while the app is hidden; each price turned
                                 back into the listing key of its market (a symbol not asked for dropped); evaluates it, firings in front (sync stream →
                                 SnackBar), a notification while hidden, queued without permission, all titled with titleOf(key); AlertFiring.symbol
                                 = listing key; ensurePermission(); injectable now; no timers
  state/mvrv_feed.dart           MvrvFeed (app-wide, owned by FinChartApp): support(key) (supported / unsupported / unknown from the catalog; the asset
                                 is mvrvAssetOf(key) = the listing's coin lower case, 018),
                                 ensureCatalog() (once per run, a failure again after 1 h), ensure(asset) (no series, or yesterday (UTC) missing and
                                 the last try ≥ 1 h ago), retry(), stateOf() → sealed MvrvState (loading / ready(z) / failed); injectable now
  state/stablecoin_feed.dart     StablecoinFeed (app-wide, owned by FinChartApp, 024): one series of both coins; ensure() (no series, or a coin
                                 lacks yesterday (UTC) and the last try ≥ 1 h ago; a running load shared), retry(), state → sealed StablecoinState
                                 (loading / ready(series), kept while a reload runs or fails / failed); nothing stored; injectable now
  state/holders_feed.dart        HoldersFeed (app-wide, owned by FinChartApp, 029): per coin and form; ensure() (stored days first, then a
                                 request when the newest day is older than yesterday (BTC) / eight days ago (ETH) and the last try ≥ 1 h ago (stored, holdersAttempts),
                                 from the newest day minus 7, merged and stored; shared loads), retry(), stateOf() → sealed HoldersState
                                 (loading / ready(series) kept on failures / failed); budget 6 an hour, 12 a day (holdersRequests, across
                                 restarts; budgetUsed without a request); injectable repository, store, now
  state/coin_icon_feed.dart      CoinIconFeed (app-wide, owned by FinChartApp, 017): ensure(coin) (never awaited: memory, else coinIcon.<COIN>, else
                                 one download per coin, at most 4 at once; a miss asked again only 24 h later), stateOf() → sealed CoinIconState
                                 (loading / ready(svg) / missing); accepts SVG ≤ 32 KB that renders() (flutter_svg compile); a failed store write
                                 keeps the icon for the run; raises the flutter_svg cache to 256; injectable repository, store, now, canRender
  state/candle_feed.dart         CandleFeed (chart page): stream before fetch, buffer during a fetch, request id, viewResetCount, catch-up on LiveResumed,
                                 pause() / resume()
  state/price_feed.dart          PriceFeed(hub) (watchlist): per market in use one fetch, one stream and one day-open loop (018), keys turned into
                                 source symbols and back (others dropped); fetched prices overlaid with live prices, setSymbols() (only changed
                                 markets resubscribe), pause() / resume(); statusOf(market) / errorOf(market), status (worst) / error (first),
                                 refreshMarket(market) (one banner's retry);
                                 day opens of rows without one for today after every price fetch, merged (missing rows and failures retried after
                                 2, 4, 8 s, every row refetched after 00:00 UTC), changes; injectable now
  util/format.dart               formatPrice() (decimals by price level), formatVolume() (K/M/B), formatSignedVolume() (+ for positive values), formatTime(),
                                 formatPercent() (`+2.35%`, `0.00%`), percentSign() (sign of the rounded value, for the colour),
                                 snapPrice() (rounded to the decimals formatPrice() shows), formatRatio() (Fibonacci ratios: `0`, `0.236`, `1.618`),
                                 formatUtcDate() (`yyyy-MM-dd` of the UTC day), formatUtcMoment() (`yyyy-MM-dd HH:mm` UTC, nearest minute; 023)
  util/contrast.dart             textColorOn(fill): black or white by luminance (coin badge text; CandleChartPainter.labelTextOn() delegates)
  util/app_version.dart          appName (`fin_chart`), appVersionDefine (String.fromEnvironment FIN_CHART_VERSION, set only by
                                 scripts/release.sh publish), AppVersion (version, build), parseAppVersion() (`0.2.0+2`; anything else
                                 null = development build), pure (030)
  screens/watchlist_screen.dart  home: one list (All or a group, switched by chips) with live prices and change % from PriceFeed (pull to refresh), live
                                 only while its route is current and the app visible; sort menu; manual order as ReorderableListView + row menu
                                 (move up / down, groups dialog); a sorted order held while a finger is down or the list scrolls; new group /
                                 rename / delete dialogs; app bar menu → language dialog and menu-about → about-dialog (030: appName,
                                 appVersion(version, build) or developmentBuild, licences button); not-live indication; CoinAvatar (40 px,
                                 avatar-<KEY>, source mark) as each row's leading (017); rows keyed row-<KEY> show the source symbol, the perpetual
                                 mark row-perp-<KEY> and, while the row's market reconnects, row-offline-<KEY> (semantics rowNotLive); one
                                 banner per market whose prices failed, prices-error-<market id> (pricesError(marketName(), error)) with
                                 prices-retry-<market id> (refreshMarket(), that market only) (018)
  screens/symbol_search_screen.dart  search across the catalogs of every offered market, loaded at once through the hub (fetchPrices());
                                 searchListings(): the symbol or the coin ignoring case on both sides, at most 100; source chips
                                 search-source-<all|id> and kind chips search-kind-<all|spot|perpetual>; search-failed-<market id> with
                                 search-retry-<market id> (that market only); a typed symbol without a result is Binance spot; results
                                 search-result-<KEY> with search-perp-<KEY>; CoinAvatar (32 px, search-avatar-<KEY>, source mark) (017, 018)
  screens/chart_screen.dart      the chart of one listing key: its market's repository from the hub and the source symbol for the CandleFeed (018);
                                 interval switch (15m/1h/4h/1d/1w), owns a CandleFeed (paused while the app is hidden), computes indicators from
                                 setupFor(symbol) and passes them to CandleChart with the remembered view; saves views (not while loading);
                                 not-live indication; drawing tool row (tool-hline / tool-trend / tool-fib / tool-text / tool-vline (026, the
                                 horizontal_rule glyph turned upright), compact buttons so 5 tools + 3 actions fit 360 px; drawing-alert sheet for lines,
                                 drawing-edit for notes, drawing-style → _StyleSheet (style-sheet, style-color-<i>, style-size-<i>; 013),
                                 drawing-delete; choosing a tool clears the selection), _NoteDialog (note-field ≤ 100, note-save / note-cancel),
                                 alerts-button; newDrawingStyle = drawingStyleFor(tool.kind) for the preview;
                                 MVRV Z: _ensureMvrv() (catalog, then values unless unsupported; never awaited) on open, interval switch, onShow
                                 and when the switch turns on; MvrvPane from the feed state; stablecoins (024): _ensureStablecoins() at the
                                 same moments, StablecoinPane from the StablecoinFeed state (retry = feed.retry());
                                 holders (029): _ensureHolders() at the same moments, HoldersPane from the HoldersFeed state (ETH always by
                                 holding time; other coins unsupported);
                                 title (017): chart-title (one semantics node, chartTitleSemantics()) = chart-avatar (28 px) + symbol + chart-source
                                 line (chart-source-icon, sourceAndKind(source as is, translated market kind))
  screens/alerts_screen.dart     `/alerts`: every alert of every listing, titled titleOf(key) (type, level now, once / every time, state), switch and
                                 menu per row (alert-row-<KEY>-<id>), notifications-off banner
  widgets/candle_chart.dart      CandleChart (gesture state, viewResetCount, initialView, onViewChanged; paneHeights / onPaneHeightsChanged and
                                 the border drag (028: _resize from _onPointerDown, past the touch slop, double tap by time stamps, resizeRow
                                 cursor); SubPane.pane; PaneLayout(subShares) with subPaneHeight(k) / borderAt(); painter subShares /
                                 activeBorder / accentColor; drawings, DrawingTool hline / trend / fib / text /
                                 vline (each with its DrawingKind; vline places VerticalLine(slotStartAt(x)) and a move snaps per slot, 026),
                                 newDrawingStyle (preview style, 013),
                                 _pendingStart for two-point tools with a preview, selection, onPlace / onPlaceNote / onSelect / onMove;
                                 moved price range _movedRange with PricePan _pan and pointer tracking (a gesture with two pointers never
                                 moves prices), the price-fit button (cached instance, shown while moved; 022); moonPhases (023): the legend's
                                 moon-legend line (phase name + UTC moment) only with the crosshair on a candle whose span holds a phase) +
                                 CandleChartPainter (price pane + bands + sub-panes + drawings: Fibonacci levels with labels, note boxes; frame(size)
                                 with noteSize = noteBoxSize(); bounded label layout cache labelLayout(), labelCacheEnabled for the paint test;
                                 strokeOf(drawing, selected) → colour / width / dashed (013), fibJoiningWidth(), labelTextOn() for the axis price box;
                                 moonPhases, moonMarks(size) (events of the visible span from the first candle, empty area included, at xOfTime(),
                                 8 px above the pane bottom), painted under the candles: disc = new moon, ring = full moon, radius moonMarkRadius 5; 023);
                                 showDateLines (CandleChart and painter, 025), dateLines(size) (periodStarts() of datePeriodFor(interval) from
                                 max(first candle, timeAt(0)) to timeAt(chartWidth) + 1 ms, at xOfTime()), dateLineDash / dateLineGap 4,
                                 dateLineWidth 1, dateLineColor (text colour at 35 %): one drawRawPoints() call after the grid and the pane
                                 separators, before the pane clips, x clamped to the plot width, from the plot top to the last pane's bottom;
                                 MvrvPane (values, upperZone, MvrvPaneStatus ready / loading / unavailable / unsupported, latest, onRetry;
                                 mvrv-retry; mvrv-legend-value / -latest / -status / -source (Coin Metrics, 024));
                                 StablecoinPane (024: values per coin, form, StablecoinPaneStatus ready / loading / unavailable, latest,
                                 dayNote daily / intraday / weekly, onRetry; stacked bars by _paintStablecoins(); stablecoin-legend-day /
                                 -usdt / -usdc / -status / -source, stablecoin-retry); HoldersPane (029: values per group, form,
                                 HoldersPaneStatus ready / loading / unavailable / unsupported, latest, intraday, onRetry; one line per group by
                                 _paintHolders(); holders-legend-day / -<group> / -status / -source (BGeometrics), holders-retry);
                                 the MVRV, stablecoin and holder legends are the only sub-pane legends that take taps (legendTakesTaps)
  widgets/price_pan.dart         PriceRange (lo, hi, value equality), movePriceRange() (height kept, lowest price within
                                 [min(0, lo), max(lo, 10 × highest high)]), PricePan (one drag: activates past 10 px from the
                                 press, moves the range shown then by the whole vertical distance; cancel()), pure (022)
  widgets/chart_frame.dart       ChartFrame: price range (fitted, or priceRange when moved, 022; drawings never count), yOf / priceAt, xOfIndex, xOfTime / timeAt (interpolated between candle
                                 starts, extrapolated by the interval), slotEnd(i) (next candle start or start + interval, 023), inPricePane; noteSize / noteRect() (note box: left edge at the anchor, centred,
                                 shifted left at the plot edge); slotStartAt(x) (the candle start under x, extrapolated by the interval outside the
                                 candles, 026), inPlot(); hitDrawing() (null outside the plot; vertical lines first, in every pane, then the other kinds
                                 in the price pane only, 026; 12 px, last drawn wins; Fibonacci points 0 / 1, levels in the time span,
                                 joining line; notes inside the box + 4 px or at the anchor), pure
  widgets/chart_viewport.dart    ChartViewport (visible, offset; clamp / pan / zoom / follow / indexAt; remember() / restore() ↔ RememberedView), pure
  widgets/coin_avatar.dart       CoinAvatar (017; symbol holds the listing key, the coin from iconCoinOf(), the source mark from its market, 018):
                                 the coin icon (coin-icon, SvgPicture.string, errorBuilder → badge) or the letter badge (coin-badge,
                                 badgeColor() / textColorOn()) at a fixed size; showSource overlays the source icon (coin-source / coin-source-icon,
                                 40 % + a 4 % ring of the scaffold background) at the bottom-right; listens to the feed but rebuilds only for its own
                                 coin; picture and letters excluded from semantics, the source mark reads its name
  widgets/indicator_sheet.dart   indicator bottom sheet of one symbol (add / remove moving averages; Bollinger Bands, volume, Delta, CVD, RSI, MACD switches
                                 and parameters; moon-switch after Bollinger Bands (the app-wide setMoonPhases(), 023) and date-lines-switch right after it (the app-wide setDateLines(), 025); mvrv-switch, ensureCatalog() on open, disabled with mvrvUnsupported for an unsupported asset; stablecoin-switch after it and, while on, the stablecoin-form segmented button (stablecoin-form-issued-redeemed / -net), both setStablecoins() (024); holders-switch after it (disabled for coins other than BTC / ETH) and, while on, holders-form (holders-form-time / -amount, the amount disabled for ETH), both setHolders() (029); pane order; "Reset this chart" and "Make default" with confirmation dialogs)
test/
  indicators/                    sma / ema / macd / rsi / bollinger / volume_delta numeric tests; mvrv (Z-Score vs a two-pass computation incl.
                                 6 000 days, alignment 15m / 1h / 4h / 1d / 1w, mvrvLatest, axis range; SC-002 on recorded BTC days in fixtures/);
                                 stablecoin_flows (024: alignment on every interval incl. weekly sums and local-time candles, latest common day,
                                 stacked bars in both forms, axis range)
  util/                          formatting functions; app_version_test (030: the define's form, development builds)
  models/                        IndicatorSetup and RememberedView / ChartKey: JSON round trips, corrupt and partial data; DayOpen, ListSort / sortSymbols
                                 (incl. 200 symbols < 100 ms), ListId / WatchGroup / validateGroupName / nextGroupId; Drawing JSON / ids / moves,
                                 FibRetracement levels / order, TextNote validity (emoji and combined characters count once), alertLevel / evaluateAlert;
                                 DrawingStyle validity / JSON, style carried by every copy, stored only when not default (013);
                                 moon_phase_test (023): every new and full moon of 2009-2040 within 10 minutes of the USNO table recorded in
                                 fixtures/ (largest difference 42 s), alternation and spacing, span bounds, ΔT; date_period_test (025):
                                 datePeriodFor() bands, periodStarts() over 2009-2040 (midnights, Mondays, the 1st, January 1st, leap years),
                                 bounds, local-time arguments; stablecoin_test /
                                 stablecoin_config_test (024): coins, flows from rows (first day, gaps, clamp), config JSON and defaults;
                                 pane_heights_test (028): limits, validity, JSON and bad entries, the default rule for 0-6 sub-panes,
                                 resolveSubShares() (mixed, order, clamping, scaling never under 8 %, raised to 10 %), resizeBorder() (every limit,
                                 sum one)
  data/                          Binance response parsing (with http MockClient), stream parsers, candle merge, LiveConnection (testWidgets clock);
                                 settings_store_test: setup / view keys, legacy keys, groups / listSorts / shownList, unreadable values, 200 entries,
                                 drawing styles and drawingStyles (013);
                                 parseDayOpens / fetchDayOpens (chunks, per-symbol retry); Coin Metrics parsing, paging and errors;
                                 coin icons (017): svgFromModule() on the recorded BTC module in fixtures/, isSvg(), jsDelivr URL / 404 /
                                 errors, coinIcon / coinIconMisses keys and a storage whose calls throw; Bybit, Hyperliquid and Coinbase (018):
                                 parsers on recorded answers and stream messages in data/fixtures/, requests, errors and day opens with MockClient,
                                 live subscriptions and pings with fake sockets; trade_candle (foldTrade, periodStart); market_hub; LiveConnection
                                 subscribe / keepAlive; Coin Metrics stablecoins (024): parseStablecoinDays() on the recorded answer
                                 data/fixtures/coin_metrics_stablecoins.json, the request, paging, errors, SC-001 (every recorded day equals the
                                 formulas on the raw values)
  state/                         AppState behavior and persistence (per symbol, views, reset and default, order and sort, groups); CandleFeed /
                                 PriceFeed (incl. day-open retries and the midnight timer on the testWidgets clock); drawings and alerts; AlertMonitor
                                 (subscriptions, delivery in front / hidden / queued, quiet period, reconnect, restart); MvrvFeed (catalog, shared
                                 loads, hourly refetch while yesterday is missing, retry); setMvrv(); setDrawingStyle() and remembered styles (013);
                                 CoinIconFeed (once per coin, 4 at once, misses and the 24 h retry, size / render checks, failing storage,
                                 dispose, the default renders(); 017); StablecoinFeed (shared loads, hourly reload while a coin lacks yesterday,
                                 failure with and without a series, no repository) and setStablecoins() (024)
  l10n/                          AppLanguage, appLocale(), AppStrings helpers and value placement in both languages
  tool/                          tool/ programs: language_scan (scanner rules, command line), reply_language (verdicts, Stop hook I/O
                                 over the turn, pre-tool / post-tool modes, hook state, all hook wrappers), transcript (blocks, turn
                                 boundaries), assertion_report and lock_report (end to end in throwaway git repositories), edit_guard
                                 (transcript tail, same-message decision, analyzer verdict, both hook wrappers end to end);
                                 verify_checks_test (020): the verifier's judgement (V2–V3); release_plan_test (030): versions, features
                                 from the index, proposals, validation, notes, the command line
  consistency/                   the consistency item (021, `scripts/test.sh --consistency`; moved from tool/, not run by
                                 `--no-timing`): readme_test (019): README's launch configurations, tasks, scripts and options
                                 exist, no outdated emulator / live-data statement, the feature list and layout match the
                                 repository; check_items_test (020): the item list (C1–C4, `changes` L1–L3), the workflows
                                 (W1–W5, W7), the planned protection and README's check table agree;
                                 integration_manifest_test: the integration manifest against the wrapper table of 014
                                 data-model.md; no lib/ file or quickstart says "verified / checked by hand"
  widget/app_flow_test.dart      main user flows incl. language switching, live chart / watchlist, connection, empty area, change %, order and sort
                                 (hold under a pointer / scroll), groups; drawings (horizontal lines, trend lines, Fibonacci retracements, text notes
                                 and the note dialog, alerts, alert list; drawing style sheet, remembered styles and previews, 013);
                                 coin icons, the chart source line and the source marks with their semantics, the licence entry (017)
  widget/coin_avatar_test.dart   CoinAvatar states, badge letters / colours, fixed size, draw failure → badge, semantics, source overlay (017)
  widget/market_sources_flow_test.dart  018 flows with one FakeRepository per market: search (chips, kPEPE, failures and retry), rows and charts of
                                 other markets, the same pair on several markets (rows, drawings, old route, alerts by market), indicators /
                                 MVRV / drawings / alert list on every market, one market failing; searchListings()
  widget/mixed_sources_perf_test.dart  SC-004 (018): 200 entries over six markets vs 200 Binance entries, ≤ 1 ms more per row built or scrolled, live
                                 updates within 10 %; searchListings() over 6 000 symbols within one frame per keystroke
  widget/watchlist_icons_perf_test.dart  SC-001 / SC-002 (017): 200 rows, ≤ 1 ms more per row built or scrolled with icons than with badges,
                                 live updates within 10 %, also with stored icons and a failing service
  widget/chart_viewport_test.dart  ChartViewport limits, follow and indexAt
  widget/chart_frame_test.dart   ChartFrame range (fitted and moved, 022), price / time mapping, hitDrawing (lines, Fibonacci, notes), noteRect;
                                 slotStartAt(), inPlot(), vertical lines hit in every pane and before other kinds (026)
  widget/vertical_line_test.dart  026 P1-P6: lines through every pane above the pane contents, every interval and zoom, inside a longer candle,
                                 before the first candle, selected look, the time axis label and its edges, nothing else changes (TestRecordingCanvas)
  widget/vertical_line_flow_test.dart  026 F1-F8: two taps place a line on a slot start (also both empty areas), every interval / restart / no
                                 other listing, following pans / zooms / live candles, select and drag (one slot at a time) in the price pane and a
                                 sub-pane, sub-pane gestures away from lines, style and remembered style, delete, both languages, the row at 360 px
  widget/pane_layout_test.dart   PaneLayout: price pane on top / middle / bottom, with subShares (028: unequal heights, filling the plot, wrong
                                 length ignored), borderAt() (± 12 px, upperOnly)
  widget/pane_resize_flow_test.dart  028 B1-B12, S, P: border drags on a 360 px phone (only the neighbours, limits, filling the plot, stored
                                 shares), the zone (11 / 13 px, no tap / pan / price move / crosshair / drawing, with a tool or a selected vertical
                                 line, a second finger), the highlighted border, the mouse cursor, a retry legend below a border; other gestures
                                 and drawings leave the heights; other symbols and markets, reorder, switches, scaling, screen height, reset /
                                 make default, restart; double tap (300 ms / 100 px, time stamps), a jittering tap
  widget/pane_resize_perf_test.dart  SC-003 (028): a border-drag frame at most 1.1 × a pan frame (1 000 candles, indicators, 50 drawings)
  widget/price_pan_test.dart     PriceRange, movePriceRange() (direction, scale, limits L1–L4, tiny prices), PricePan (threshold, activation,
                                 cancel) (022)
  widget/price_pan_flow_test.dart  022 flows: vertical drags, sideways wobble, pans / wheel / pinch / live updates keep a moved range, two
                                 pointers, sub-panes and the time axis, price-fit (place, tooltip in both languages, refits, loads, nothing
                                 stored), drawings, crosshair and alerts in the moved area
  widget/price_pan_perf_test.dart  SC-004 (022): a vertical drag frame at most 1.1 × a horizontal one (1 000 candles, indicators, 50 drawings)
  widget/moon_phase_marks_test.dart  023 M1-M7: marks off / on, positions at xOfTime() on every interval and zoom, empty area, nothing before
                                 the first candle, edges, moved range, nothing else changes, discs / rings under the candles (TestRecordingCanvas)
  widget/moon_phase_flow_test.dart  023 S1-S2, L1-L4: the moon-switch in two taps, on for every symbol / interval / market, both languages;
                                 the moon-legend with the crosshair only, a phase at a candle start, semantics
  widget/moon_phase_perf_test.dart  SC-003 (023): marks add at most 1 ms per paint on 1 000 daily and weekly candles
  widget/date_lines_test.dart    025 P1-P6: lines off / on, the period starts of the visible span on every interval and zoom, inside a weekly
                                 candle, empty area, edges, following pans / zooms / live candles, one drawRawPoints() call before the clips
                                 through every pane (0, 1, 3 sub-panes), dashes / width / colour, clamp, nothing else changes (TestRecordingCanvas)
  widget/date_lines_flow_test.dart  025 S1, S2, S6, P4: the date-lines-switch in two taps after the moon-switch, on for every symbol / interval /
                                 market, selection and pans with the lines on, the interval switch while loading, both languages
  widget/date_lines_perf_test.dart  SC-003 (025): lines add at most 1 ms per paint on 1 000 candles of every interval with two sub-panes
  widget/stablecoin_pane_test.dart  024 P3-P4, L1-L6: stacked bars per coin and form, axis, legend with and without the crosshair, day notes,
                                 zero days, loading / unavailable / retry, Coin Metrics credit (also on the MVRV Z legend, L5a), both languages
  widget/stablecoin_flow_test.dart  024 US1-US3: the pane on every market with one request per run, bars kept on their day through pans, zooms
                                 and live candles, off = nothing requested; switch in two taps, form, pane order, both languages; loading with the
                                 candles shown, failure and retry, a second chart sharing the load, newer candles without a bar
  widget/stablecoin_perf_test.dart  SC-003 (024): the pane adds at most 1 ms per paint on 1 000 daily and weekly candles
  widget/holders_flow_test.dart  029 flows: the pane on BTC / ETH of every market, one load per series, the switch and form (disabled for other
                                 coins, ETH by balance), order / reset / default / heights, stored days after a restart, one form failing,
                                 the budget
  widget/holders_perf_test.dart  SC-003 (029): the pane adds at most 1 ms per paint on 1 000 daily and weekly candles, both forms
  widget/drawing_stroke_test.dart  strokeOf() (default look, styles, note border, waiting alerts dashed in their own colour), labelTextOn(),
                                 noteBoxSize() per text size (013)
  widget/candle_chart_paint_perf_test.dart  a timing test, run alone (027): SC-002: 50 drawings add at most 2 ms per paint (lines; Fibonacci
                                 with and without the label cache; mixed kinds); SC-004 (012): the MVRV sub-pane on 1 000 candles; SC-004 (013):
                                 50 drawings of every kind in mixed styles; SC-003 (026): 50 vertical lines with their labels
  support/fake_repository.dart   FakeRepository: sine-wave candles, pricesError / candlesError, gates, enableLive() with test-owned streams;
                                 day opens 2 % below the prices by default, setChanges(), dayOpensError / dayOpensFailures / dayOpensGate,
                                 pushPriceToAll() (every open price stream of a symbol: watchlist and alert monitor); takerBuyVolume = false for
                                 candles without it (018); binanceHub(repository) for tests of one market
  support/fake_alert_notifier.dart  FakeAlertNotifier: settable permission, records requests and shown notifications
  support/fake_onchain_repository.dart  FakeOnChainRepository: settable assets (default btc, eth) and days, errors, gates, request log
                                 (dayRequests(), assetRequests); mvrvDays() builds a series; stablecoinSeries, stablecoinError / stablecoinGate,
                                 stablecoinRequests, stablecoinSeriesOf() builds one (024)
  support/fake_holder_supply_repository.dart  FakeHolderSupplyRepository (029): days per coin and form, errors, gates, request log,
                                 costs (requestCount, default 1), daysOf()
  support/fake_coin_icon_repository.dart  FakeCoinIconRepository (017): icons per coin (missing = no icon), errors per coin or for all, gates,
                                 request log and running / maxRunning; testSvg(color)
integration_test/                integration tests (014), never run by scripts/test.sh: device_test.dart (Android emulator) and
                                 web_test.dart (headless Chrome) run the groups of src/ (notifier-device / notifier-web, market,
                                 onchain (incl. the stablecoin history, 024), icons (017), app, bybit / hyperliquid / coinbase (018, src/source_groups.dart: catalog and prices within
                                 5 s, candles of every interval, day opens, live prices and candles); each with negative controls); src/manifest.dart lists groups, platforms and the
                                 wrappers they cover; src/integration_case.dart (every case a testWidgets: the browser binding
                                 records only widget tests); src/report.dart (web summary as report data); preferences use the
                                 itest. prefix so the owner's flutter. entries are never touched
test_driver/integration_test.dart  host side of the web run: prints the summary lines the web entry reports
tool/
  language_scan.dart             development check, not part of the app: CJK in Dart sources as comment / text / code, used by check_language.sh
  reply_language.dart            language hook logic: questions / command descriptions (pre-tool, deny once), messages since the last step
                                 (post-tool), the whole turn (Stop, send back once); state in .dev/hooks/; `--file [--min]` for manual use;
                                 verdicts chinese / tooShort / english / japanese / mostlyEnglish (016); `--calibrate` (counts only)
  transcript.dart                reads assistant text / thinking blocks of a Claude Code transcript from a byte offset; current turn
  edit_guard.dart                Dart edit order guard (010): `--hook pre-edit` refuses a second Edit / Write of one .dart file in one
                                 assistant message (tool_use lines of the transcript tail, same message.id); `--analyzer-verdict <file>`
                                 classifies dart analyze output (unused-* warnings only → information)
  assertion_report.dart          report of assertions and test cases changed / removed and skip markers added since develop
  lock_report.dart               report of pubspec.lock package version changes since HEAD and whether pubspec.yaml changed
  verify_checks.dart             judgement of a pushed head's checks on GitHub (020): required contexts present, ci/* within
                                 15 min and local/* within 60 s of the push, blocked exactly when a required check is not
                                 green (only the current head of a protected, non-draft pull request); `pr` / `head` modes
                                 for scripts/verify_pr_checks.sh, pure functions tested in test/tool/verify_checks_test.dart
  release_plan.dart              the release rule (030): ReleaseVersion (parse, next by ReleaseKind), features from the added
                                 specs/NNN-* directories and their specs/README.md rows (`Bug fix:` = fix), validateRelease()
                                 (form / notGreater / tagged; unindexed), releaseNotes() (links at the tag, APK notice, build line),
                                 `propose` / `validate` modes for scripts/release.sh (`--out`: proposal.json, notes.md, proposal.env)
.github/workflows/               checks.yml (one ci/<item> job per item of scripts/check_items.sh, pinned Flutter from
                                 dev_config/flutter-version, GitHub-owned actions pinned by SHA, no secrets) and
                                 session-log.yml (ci/session-log for pull requests into develop) (020)
specs/                           architecture.md, NNN-slug/ feature specs, legacy/ design documents
.specify/                        Spec Kit: memory/constitution.md, templates/overrides/, scripts/, extensions/git/
```

Principles (architecture conventions; the general principles are in the constitution):
- Indicator calculations are pure functions without Flutter dependencies in `lib/indicators/`, each with unit tests.
  They return a `List<double?>` as long as the input, with `null` where there is not enough data (the chart skips those).
- Screens never call HTTP directly; always through a repository interface (`MarketRepository` for market data, `OnChainRepository`
  for daily on-chain values, `CoinIconRepository` for coin icons), replaced by a fake in tests.
- A new market (Taiwan stocks, US stocks, ...) is a `MarketRepository` implementation plus a `Market` value and its source icon,
  without changing screens (restated by 018, owner decision of 2026-11-29). Every entry is a listing key (`Listing`, 018): repositories
  speak source symbols, feeds translate per market both ways; a bare key is Binance spot, as stored by earlier versions.
- Keep dependencies minimal (Constitution IV).

## Implementation Conventions

- **Material import**: this project uses `package:material_ui/material_ui.dart`,
  **not** `package:flutter/material.dart`. New files use the same import (`gestures` and `foundation` still come from `flutter/`).
- **Passing state**: no provider or similar package. `AppState` and `MarketRepository` are passed down through constructors
  (`FinChartApp` → `WatchlistScreen` → `ChartScreen` → `IndicatorSheet`); screens listen with `ListenableBuilder`.
- **AppState mutators**: validate first and return `false` without changing state when invalid; an unchanged value returns `true`
  without notifying or writing; when valid and changed, update → `notifyListeners()` → write to `SettingsStore`. Moving averages are
  deduplicated by `id` (`'<type>-<period>'`) and sorted by period.
  Indicator settings are per symbol: every indicator mutator takes `String symbol` first, changes only that symbol's own setup (a copy of
  `defaultSetup` when it has none) and writes only `setup.<SYMBOL>`; read them with `setupFor(symbol)`. `ChartScreen.initState()` calls
  `openSymbol(symbol)`, which copies the default on first open without notifying (safe during a build). A new indicator setting goes into
  `IndicatorSetup` (field, `copyWith`, `==`, JSON with its default for older stored values), not into a new key.
  Watchlist lists are addressed by `ListId` (`ListId.all` = the `watchlist`, `ListId.group(id)`): `moveSymbol` / `setSort` take the list,
  a sort never rewrites a manual order, an unknown group is invalid; `removeSymbol` removes from every group, `removeFromGroup` from one.
  Other setting types follow the same pattern with a new key in `SettingsStore`;
  read failures or corrupt data always return `null`, and `AppState` falls back to the default.
- **Wiring indicators into the chart**: `ChartScreen._buildChart()` computes indicators from close prices with the settings of
  `state.setupFor(symbol)`;
  price pane overlay lines are wrapped in `ChartOverlay`, price pane bands (upper / middle / lower + fill, e.g. Bollinger Bands) in `ChartBand`,
  and sub-panes in `SubPane` (sealed: `VolumePane`, `DeltaPane`, `RsiPane`, `MacdPane`, `MvrvPane`, `StablecoinPane`, `HoldersPane`);
  `CandleChart` itself computes no indicators. The vertical order (price pane included) comes from `setupFor(symbol).paneOrder`, by default
  price → volume → Delta/CVD → RSI → MACD → MVRV Z → stablecoins → holders; `ChartScreen._subPane()` produces the enabled sub-panes in order, the price pane position
  is passed as `CandleChart.pricePaneIndex` (the number of sub-panes above the price pane), and `PaneLayout` computes each pane's top.
  A new sub-pane type also needs a `ChartPane` value (previously saved orders get it appended automatically).
  `DeltaPane` holds both the Delta histogram and the CVD line (shown when either `DeltaConfig` or `CvdConfig` is enabled; the other is
  passed as `null`), each scaled separately; with CVD shown the right axis labels CVD (in the line color), otherwise Delta.
  Delta/CVD are computed from volume and `takerBuyVolume`; data sources without taker buy volume show "—".
  For a new sub-pane indicator: add a `SubPane` subclass and the matching branches in `CandleChartPainter`'s `_range()`, `_drawAxisLabels()`,
  the painting `switch` and `_SubPaneLegend` (the sealed class makes the analyzer point out missing places).
  `MvrvPane` (012) and `StablecoinPane` (024) are the sub-panes fed from outside the candles: their values come from the app-wide
  `MvrvFeed` / `StablecoinFeed` (daily, UTC), aligned with `mvrvForCandles()` / `stablecoinForCandles()`; the chart never waits for them
  (`_buildChart()` also listens to both feeds), and their legends are the only ones that take taps (`mvrv-retry`, `stablecoin-retry`;
  `CandleChart` lets them through `IgnorePointer` via `legendTakesTaps`); both credit Coin Metrics (`AppStrings.onChainSource`). A new
  sub-pane fed by a market-wide daily series follows this pattern; its switch stays per symbol in `IndicatorSetup` (it takes height,
  so its place belongs to each chart's pane order).
  `HoldersPane` (029) is fed from a second on-chain source, `HoldersFeed` over `HolderSupplyRepository` (BGeometrics), and is
  the one on-chain feed that stores its days on the device: a source with a low daily cap (here 15 requests a day per
  address) gets stored days, an incremental refresh only when a day is missing, and an app-wide request budget counted
  with stored times; the repository reports each load's cost (`requestCount()`). A future rate-limited source follows it.
  Moon phase marks (023) are not an indicator of a symbol: one app-wide switch (`AppState.moonPhases`, key `moonPhases`, outside
  `IndicatorSetup`, so reset and make default leave it), passed by `_buildChart()` as `CandleChart.moonPhases`; the painter computes the
  events of the visible span itself (`moonMarks()`), so nothing is computed in the screen. A future app-wide overlay follows this pattern.
  Date lines (025) are the second such overlay (`AppState.dateLines`, key `dateLines`, `CandleChart.showDateLines`, `dateLines()`); they
  reach every pane because the painter draws them after the grid and the pane separators but before the per-pane clips, so an overlay
  meant for every pane belongs in that step, one meant for the price pane only inside its clip.
- **Chart coordinates**: `ChartViewport` (pure, `lib/widgets/chart_viewport.dart`) holds `visible` = number of visible candles (at least 10)
  and `offset` = number of candles scrolled out to the right of the newest one (0 means aligned with the newest; negative down to
  `-visible / 2` = an empty area right of the newest candle with only grid lines, where `indexAt()` is `null`). `CandleChart` resets the
  view only when `viewResetCount` changes (loads, and a confirmed "Reset this chart" through `ChartScreen._manualResets`), to
  `ChartViewport.restore(initialView, candles)`: the chart's remembered view (`AppState.viewFor(symbol, interval)`) or the default view;
  other candle list changes keep it with `ChartViewport.follow()`. The view is reported with `onViewChanged(viewport.remember(candles))`
  when a drag or pinch ends and after each wheel zoom step (never per frame, live update or crosshair), and `ChartScreen._saveView()`
  ignores it while the feed is loading (the previous interval's candles are still shown). Pane heights (028) come from the app-wide
  `AppState.paneHeights` (`PaneHeights`, a share of the plot height per sub-pane kind) through `resolveSubShares()` into
  `PaneLayout(subShares)`; a kind never resized takes the rule from before (`subPaneShare()`: 30% for one sub-pane, 50% for
  two or more, equal heights), so nothing stored means that layout; the price pane takes the rest. A first pointer within
  `PaneLayout.borderZone` (12 px) of a separator is decided in `_CandleChartState._onPointerDown` (`_startResize()`) before
  every other gesture; the tap, scale and long-press handlers return while `_onBorder`; the drag ends with one
  `onPaneHeightsChanged`. The price axis on the right is 64 wide and the time axis at the bottom 22 high.
  Drag, zoom and long-press crosshair state lives in `_CandleChartState` (a `ChartViewport` plus the selected index), shared by the price
  pane and the sub-panes.
  The price range (022) is fitted to the candles in view or *moved*: `_CandleChartState._movedRange` (`PriceRange`, absolute prices),
  set by a one-pointer drag in the price pane rows past `PricePan.threshold` (10 px from the press), passed as
  `CandleChartPainter.priceRange` into `ChartFrame`, so every price ↔ y still goes through `frame()`. It stays during pans, zooms and live
  updates, is cleared by `price-fit` and by every `viewResetCount` change, and is never stored. Widgets rebuilt on every drag frame that do
  not change (the `price-fit` button) are kept as one instance (SC-004).
- **Drawings and alerts** (009): drawings belong to a symbol (`AppState.drawingsFor()`, key `drawings.<SYMBOL>`) and store UTC moments
  and prices, never candle indexes. Gestures and painting use the same geometry: `CandleChartPainter.frame(size)` → `ChartFrame`
  (`_CandleChartState._frame()`); never compute prices or times from pixels any other way. Drawings never enter the price range. Without a
  tool the gestures stay as before; a drag moves a drawing only when the pointer went down on the selected one. Only lines carry alerts
  (011): the alert lives inside a `LineDrawing`, and the alert code (`alertLevel()`, `alertDrawings`, `setAlert()` / `deleteAlert()` /
  `updateAlert()`) takes lines only, so a new kind without alerts extends `Drawing` directly and a new line kind extends `LineDrawing`.
  Drawings live in the price pane (painted inside its clip, hit there only), with one exception (026): `VerticalLine` spans every pane, is
  painted in a pass of its own after the sub-panes and is hit by `hitDrawing()` anywhere in the plot, before the other kinds. A future
  kind meant for every pane follows it; every other kind keeps to the price pane.
  A drawing whose size comes from text layout (a note box) is measured by the painter and passed into `ChartFrame` (`noteSize` →
  `noteRect()`), used by painting and hit tests alike; labels go through `CandleChartPainter.labelLayout()` (cached). Dialogs for drawings
  belong to `ChartScreen` (`onPlaceNote` → `_NoteDialog`); `CandleChart` only reports gestures. Only `AlertMonitor` evaluates alerts (pure `alertLevel()` / `evaluateAlert()` in `lib/models/alert.dart`) and writes them back
  with `updateAlert()`. The monitor is the one live subscription that is not paused while the app is hidden. Widget tests that need
  notifications pass `FinChartApp(notifier: FakeAlertNotifier())`; without it the platform notifier is unsupported under `flutter test`.
  A live price for an alert test goes through `FakeRepository.pushPriceToAll()` (the monitor has its own stream).
  Styles (013): every drawing has a `DrawingStyle` (offered colour, size step); paint colour, width and dash only through
  `CandleChartPainter.strokeOf()`. A waiting alert dashes a line in its own colour (no amber line); `alertColor` is for the axis
  alert mark only. New drawings and previews start with `AppState.drawingStyleFor(kind)`, the style last chosen for that kind
  app-wide (`drawingStyles`); `addDrawing()` applies it, so callers need not. A new drawing kind adds a `DrawingKind` value and
  its default in `DrawingStyle.defaultFor()`.
- **Coin and source icons** (017): only `CoinAvatar` shows a coin icon; it calls `CoinIconFeed.ensure(iconCoinOf(key))` (the listing's coin, 018) and never
  waits (the badge shows until the state is ready, at the same size). Nothing else downloads or stores icons. A widget test that
  wants icons passes `FinChartApp(coinIcons: FakeCoinIconRepository(...))`; without it the app shows badges only and never reaches
  the network. Source names (`MarketSource.displayName`) are shown as is; market kinds go through `AppStrings.marketKind()`.
  A new market source adds a `MarketSource` value with its bundled `assets/sources/<id>.svg` (the web3icons exchange
  "background" variant, MIT) and its `Market` values with their symbol pattern and coin rule in `lib/models/listing.dart` (018).
- **Navigation**: pages that must survive a reload use named routes (`Navigator.pushNamed(ChartRoute(...).location)`),
  never an anonymous `MaterialPageRoute` push; a new page of this kind adds an `AppRoute` subclass plus `parse()` and `FinChartApp._buildRoute()`.
  When in-page state must show in the URL (e.g. switching the interval), use `SystemNavigator.routeInformationUpdated(..., replace: true)`.
  Temporary pickers (e.g. symbol search) may keep anonymous routes. URLs use the default hash form (`/#/chart/...`).
- **Async loading and live data**: page data lives in a feed (`CandleFeed` for the chart, `PriceFeed` for the watchlist) that
  opens the live stream before every fetch, buffers updates during the fetch and drops stale responses with its request id;
  screens own the feed, listen with `ListenableBuilder` and forward user and lifecycle events (`AppLifecycleListener`,
  `ModalRoute.isCurrentOf` for the watchlist). Always check `mounted` (or the feed's disposed flag) after an `await`.
  In `testWidgets`, do not await a stream subscription's `cancel()` future from the root zone inside code under test
  (it never completes on the fake clock); `LiveConnection` closes sockets without awaiting for that reason.
- **User-visible text**: never a string literal in a widget. Add a member to `AppStrings` (`lib/l10n/app_strings.dart`; a getter, or a
  method with parameters for texts with values), then implement it in both `AppStringsZhHant` and `AppStringsEn` (the analyzer reports a
  missing one). Pass values already formatted (`formatPrice()`), so each language only places them. Read texts with
  `AppStrings.of(context)` in `build()`; store errors and validation states as values (error objects, enums, booleans) and turn them into
  text in `build()`, so they follow a language change. Models and data carry no display text: labels of enums go through helpers such as
  `paneName()` / `cvdLabel()`, `MarketDataException` is rendered with `errorText()`. Symbols, numbers, intervals and indicator
  abbreviations (MA, EMA, BB, RSI, MACD, Delta, CVD) are not translated. The language follows only `AppState.language`
  (default `zh-Hant`), never the device; it is changed only in the watchlist app bar menu.
- **Analyzer**: `strict-casts` is on, so JSON values need explicit casts (`as int`, `as String`); single quotes for strings; functions declare return types.
- **Tests**: tests that use settings persistence call `SharedPreferences.setMockInitialValues({})` first;
  widget tests use `FakeRepository` (`test/support/fake_repository.dart`, sine-wave fake data; `enableLive()` gives test-owned live
  streams fed with `pushCandle()` / `pushPrice()` / `push*Status()` / `push*Resumed()`) and find widgets by `Key(...)`
  (e.g. `Key('indicators-button')`, `Key('live-offline')`). After pushing a live event, use `pumpAndSettle()`: one `pump()` delivers
  the event but the rebuild it schedules is drawn in the next frame.
  Test and group names are English. Tests contain no CJK: Traditional Chinese expectations come from `AppStringsZhHant()`
  (e.g. `find.text(zh.watchlistTitle)`), English flows assert English literals. `tester.pageBack()` only knows the English back
  tooltip; use the `tapBack()` helper in `app_flow_test.dart`, which reads the tooltip from `MaterialLocalizations`.
- **Comment language**: English, including documentation comments; developer-only messages (e.g. `ArgumentError`) too.
- **Dev config files**: `.claude/` and `.vscode/` are mirrors of `dev_config/claude/` and `dev_config/vscode/`.
  `scripts/install_dev_config.sh` shows the planned add / update / delete list and then makes them identical (files that exist only in the
  installed copy are deleted; `.claude/settings.local.json` and `.claude/worktrees/` are preserved). Change hooks, skills or VS Code
  settings in `dev_config/` and run the script to sync. The git hooks are used in place from `dev_config/git/hooks/` (not copied).
- **Spec Kit files**: `specify init`, `specify integration upgrade` and `specify extension add|remove` write skills into `.claude/skills/`;
  run `scripts/speckit_sync.sh` right after them to pull the `speckit-*` skills into `dev_config/claude/skills/` and record the version in
  `dev_config/speckit-version` (the install script refuses to run until then, so it cannot delete fresh skills).
  `.specify/` is managed by the CLI and committed directly; `.specify/memory/constitution.md` changes only through `/speckit-constitution`
  with the user's approval.
- **Environment**: `scripts/_env.sh` adds `~/development/flutter/bin` and `~/Android/Sdk` to PATH, so the scripts run without `~/.bashrc`;
  when `flutter` is not found when called directly, use the scripts in `scripts/`.
  `bootstrap.sh` is the one-time WSL setup (Flutter SDK, Android SDK, uv + Spec Kit CLI, platform files); daily work does not touch it.
  The platform folders `android/` and `web/` are committed; `android/app/src/main/AndroidManifest.xml` declares the `INTERNET`
  permission (needed by release builds) and `POST_NOTIFICATIONS` (alerts, asked at run time on Android 13+).
  `flutter_local_notifications` 23 (notifications on Android and the web, 009; reason in its research D8) needs
  `compileSdk = 37`, core library desugaring (`desugar_jdk_libs`) and `multiDexEnabled` in `android/app/build.gradle.kts`. When regenerating them with `flutter create`, delete the generated `test/widget_test.dart`.
  `analysis_options.yaml` excludes `web/**` and `android/**` (owner-approved on 2026-11-23): Flutter's analysis options migration
  adds an exclude for every platform folder on each `flutter pub get` or build, with no opt-out; these folders hold no Dart code.
  A new platform folder brings a new exclude the same way, which needs the owner's approval like any change to the file.
- **Temporary files**: files the assistant writes by hand (intermediate results, throwaway scripts, worktrees, outputs that do not
  belong in the project) go to the session scratchpad named in the system prompt or to `.dev/`, never to `/tmp` or other system folders.
  Fixtures that tests create and delete themselves (e.g. the throwaway git repositories in `test/tool/`) are not covered.
  Reason: files outside the scratchpad are not cleaned up and are not visible to the owner.

## Market Data

- REST: `https://data-api.binance.vision` (public market data, no key)
  - Candles: `GET /api/v3/klines?symbol=BTCUSDT&interval=1d&limit=1000`
  - Prices and symbol list: `GET /api/v3/ticker/price`
  - Day opens (00:00 UTC): `GET /api/v3/ticker/tradingDay?symbols=["BTCUSDT",...]&type=MINI` (at most 100 symbols; one unknown symbol
    rejects the whole request with 400, so the chunk is asked again with `symbol=` per symbol). The 400 lacks the cross-origin
    header, so a browser sees a failed fetch; `GET /api/v3/ping` (with the header) tells it from an outage (015)
- Live streams (`lib/data/binance_stream.dart`): `wss://data-stream.binance.vision/stream?streams=<name>[/<name>...]` (combined form,
  symbol part lower case): `<symbol>@kline_<interval>` for the chart, `<symbol>@miniTicker` per watchlist symbol
- On-chain values (012, `lib/data/coin_metrics_repository.dart`): `https://community-api.coinmetrics.io/v4` (Community API, no key,
  CORS open, limit 6 000 requests per 20 s)
  - Catalog: `GET /catalog-v2/asset-metrics?metrics=CapMVRVCur&page_size=1000` (assets with an MVRV ratio)
  - History: `GET /timeseries/asset-metrics?assets=<asset>&metrics=CapMrktCurUSD,CapMVRVCur&frequency=1d&page_size=10000` (the whole BTC
    history in one response of about 0.8 MB; `next_page_url` followed only on the same service, at most 10 pages). The previous UTC day
    is published about a day late, so the newest candles usually have no value (the legend shows the latest published day, FR-011)
  - Stablecoins (024): `GET /timeseries/asset-metrics?assets=usdt,usdc&metrics=IssTotNtv,SplyCur&frequency=1d&page_size=10000&start_time=2009-01-01`
    (one request for both coins, about 1 MB; `usdt` / `usdc` are Coin Metrics' totals over the chains it covers). `IssTotNtv` = coins
    created that UTC day (never negative), `SplyCur` = supply at the end of the day; redeemed = max(0, created − supply change). DefiLlama
    (`stablecoins.llama.fi`) gives the supply only and is the fallback should the metrics go away
- Coin icons (017, `lib/data/coin_icon_repository.dart`): `https://cdn.jsdelivr.net/npm/@web3icons/core@4.0.61/dist/svgs/tokens/background/<COIN>.svg.js`
  (web3icons, MIT, no key, `access-control-allow-origin: *`, immutable; an ES module holding the SVG as a string; 404 for an unknown
  ticker). The CDN sees which coins are requested (accepted by the owner). The version is pinned; a later one is a deliberate update
- Holder supply (029, `lib/data/bgeometrics_repository.dart`): `https://api.bitcoin-data.com/v1/<series>` (BGeometrics, no key, CORS
  open; 10 requests an hour and 15 a day per address, reset at 01:20 UTC; a browser cannot read the `X-RateLimit-*` headers): `hodl-waves-supply`
  (13 age bands, BTC by holding time), `coins-addr-1-BTC` ... `coins-addr-10K-BTC` (six balance series, the last two summed), `eth-active-1y`
  (share last active over a year ago) × `eth-supply`; `?startday=yyyy-MM-dd` for refreshes. About four years of history; ETH series stop
  a week before today on the free plan; `unixTs` is a string for BTC and a number for ETH. Every `scripts/check.sh` with integration
  tests spends one request (web group `holders`); a 429 fails it as "quota exhausted"
- Bybit (018, `lib/data/bybit_repository.dart`): `https://api.bybit.com/v5/market/` (no key; CORS echoes the origin): `tickers?category=spot|linear`
  (catalog and prices; linear dated futures with `-` left out), `kline?category=<c>&symbol=<S>&interval=15|60|240|D|W&limit=1000`
  (newest first; daily from 00:00 UTC, also the day open with `limit=1`); a 200 with `retCode` ≠ 0 is a rejection. Live
  `wss://stream.bybit.com/v5/public/spot|linear`: `{"op":"subscribe","args":[topic]}` one topic per message (one unknown topic rejects the
  whole request), `tickers.<S>` and `kline.<iv>.<S>`, `{"op":"ping"}` every 20 s. No taker buy volume (Delta / CVD "—")
- Hyperliquid (018, `lib/data/hyperliquid_repository.dart`): `POST https://api.hyperliquid.xyz/info` (no key, CORS `*`): `meta` (perpetuals,
  delisted left out, names mixed case: `kPEPE`), `spotMeta` (spot pairs `@<index>` ↔ the app's `BASE/QUOTE` of token names), `allMids`
  (mid prices of every coin: rows and alerts use mid prices), `candleSnapshot` (candles and day opens; about 20 weight of 1 200 per minute,
  so at most 2 at once). Live `wss://api.hyperliquid.xyz/ws`: `allMids` and `candle` subscriptions, only catalog coins (an unknown coin
  silently breaks the connection's later subscriptions), `{"method":"ping"}` every 30 s
- Coinbase (018, `lib/data/coinbase_repository.dart`): REST on the Exchange API `https://api.exchange.coinbase.com/` (no key, CORS `*`; the
  Advanced Trade REST API answers browsers of a few origins only): `products` (online, not trading_disabled), `products/stats` (`last`),
  `products/<ID>/candles?granularity=900|3600|86400&start=&end=` (300 candles per window, newest first; 4 h and weekly are built from
  hours and days); live `wss://advanced-trade-ws.coinbase.com`: `ticker`, `market_trades` (the live candle is folded from trades on a
  REST seed) and `heartbeats` (without them quiet channels close after 60–90 s)

## Roadmap (following TradingView, by priority)

Done: `003-i18n-language-setting` (Traditional Chinese default and English through hand-written `AppStrings`, in-app
language selector, allow list removed). ARB files with `flutter gen-l10n` were rejected because the generated code has
analyzer issues with `material_ui` (flutter/flutter#196770, #191072); once `gen-l10n` supports `material_ui`, moving to
ARB can be reconsidered (`AppStrings` member names already follow ARB key style). See
`specs/003-i18n-language-setting/research.md` Decision 1.

Done: `005-live-updates` (live newest candle and watchlist prices over WebSocket, reconnect with catch-up, empty area right of the
newest candle).

Done: `007-per-symbol-settings` (indicator setup per symbol shared by its intervals, remembered view per symbol and interval,
"Reset this chart" and "Make default"; the settings of earlier versions become the default setup).

Done: `008-watchlist-sort-groups` (change since 00:00 UTC with retries and a midnight refetch, manual order and a lasting sort per
list held under a finger, groups as separate lists switched by chips).

Done: `009-chart-drawings-alerts` (horizontal lines and trend lines per symbol on every interval, price alerts on lines told in the app
and by system notifications, alert list).

Done: `011-fibonacci-text-drawings` (Fibonacci retracements and text notes per symbol; alerts restricted to lines by type).

Done: `012-mvrv-zscore` (MVRV Z-Score sub-pane from Coin Metrics on-chain data for every supported base asset and interval).

Done: `013-drawing-color-size` (colour and size per drawing through a style sheet, the last style per kind remembered for new
drawings, waiting alerts dashed in the line's own colour).

Done: `017-market-sources-icons` (coin icons downloaded once and kept on the device, letter badges otherwise, the source icon on
every symbol, the chart page naming the source and the translated market kind; Binance only).

Done: `018-more-market-sources` (Bybit spot and perpetual, Hyperliquid spot and perpetual and Coinbase spot next to Binance; entries
identified by listing keys without migrating stored data; search across every market; prices, live data, day opens and alerts per
market, one failing market affecting only itself).

Done: `020-github-ci-checks` (one check item list; every local item, integration tests included, on every commit and
reported to GitHub per item; `ci/<item>` checks on GitHub; protected `develop` / `main` merged through pull requests with
every required check green; the GitHub side verified by scripts; published as a new public repository).

Done: `022-price-vertical-pan` (vertical drag of the price pane into prices no candle reaches, kept during pans, zooms and live
updates, "fit prices" button; drawings and alerts at every shown price; never stored).

Done: `023-moon-phase-marks` (new and full moon marks along the bottom of the price pane on every chart, computed on the device
within a minute of the USNO table, one app-wide switch, the phase and its UTC moment in the crosshair legend).

Done: `024-stablecoin-supply-flows` (daily USDT and USDC issuance and redemption from Coin Metrics as a sub-pane per symbol, issued /
redeemed or net, stacked bars in two colours, loading and retry in the legend; the MVRV Z legend credits Coin Metrics too).

Done: `025-vertical-date-lines` (faint dashed lines at every UTC day, Monday week, month or year start by interval, through every pane
behind everything, the empty area included; one app-wide switch).

Done: `026-vertical-line-tool` (a hand-placed vertical line per symbol at a candle start, through every pane, selected and moved one
candle at a time in any pane, styled, labelled on the time axis; the drawing row made compact for narrow phones).

Done: `028-pane-height-resize` (drag the border between two panes to resize them within limits, price pane 30-90 % and
sub-panes 8-50 %; one app-wide share per sub-pane kind, kept across restarts; a double tap on a border restores the default).

Done: `029-wallet-count-pane` (BTC and ETH coins held by holding time, and BTC by wallet balance, from the keyless BGeometrics API
as a sub-pane per symbol; days stored on the device, refreshed incrementally within an app-wide request budget).

Done: `030-release-tag-versioning` (after every merge of `develop` into `main` the owner decides on a release: tag and GitHub
release with notes from the specification index and a debug-signed APK, version `0.MINOR.PATCH+BUILD` only in the tag,
decisions on the pull request, pending ones at session start, releases verified on GitHub; an About entry shows the version).

1. More indicators (Bollinger Bands, volume, Delta, CVD, RSI, MACD, MVRV Z, stablecoin flows and holder supply are done).
2. More drawing tools (rays, channels; Fibonacci, text, vertical lines and styles are done) and alert conditions beyond lines.
3. Further markets (stocks, other exchanges): each a `MarketRepository` plus a `Market` value and its source icon.

TradingView is only a reference for features and interaction; do not copy its trademarks, icons or UI assets.
Its open source projects at https://github.com/tradingview (e.g. lightweight-charts) can be consulted for chart interaction design.
