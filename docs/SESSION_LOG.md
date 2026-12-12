# Session Handoff Notes (SESSION_LOG)

Before finishing a piece of work, add a section at the end of this file. The format is always
"Done / Status / Next"; the last 60 lines are shown automatically when the project is opened again.

Entries before 2026-11-20 were translated from Chinese; paths in them (e.g. `docs/design/`, `feature/` and
`fix/` branches) are historical.

---

## 2026-11-17 Project setup

**Done**
- Project skeleton: watchlist, candlestick chart (drag / zoom / long-press crosshair), configurable MA / EMA moving averages (default MA100, MA200).
- Market data: public Binance market data at `data-api.binance.vision` (no key).
- Tests: moving average calculations, Binance response parsing, state persistence, widget tests for the main flows.
- Development workflow: `scripts/check.sh` (analyzer + tests, output saved in `.dev/logs/`), Claude Code hooks, VS Code tasks.

**Status**
- The code and tests were written in an environment without the Flutter SDK; `flutter analyze` and `flutter test` **have not been run yet**.

**Next**
0. If not done yet: `bash scripts/install_dev_config.sh` (installs the .vscode/ and .claude/ settings).
1. Run `scripts/check.sh` and fix everything from `.dev/logs/analyze-latest.log` and `.dev/logs/test-latest.log` until it passes.
2. Run once on Web (`flutter run -d web-server`) and once on an Android device to check how the chart feels.
3. Later feature candidates are in the roadmap section of `CLAUDE.md`.

## 2026-11-19 MACD sub-pane, automatic check before commit, merge into develop

**Done**
- MACD sub-pane indicator (`e291c1d`): pure function `lib/indicators/macd.dart`, `MacdConfig` settings and persistence, a 30% sub-pane below the chart (histogram + MACD / signal lines, sharing scrolling, zoom and crosshair), switch and 12 / 26 / 9 parameters in the indicator sheet; 13 new tests.
- `CLAUDE.md`: architecture adds MACD and `util/format.dart`; new "Implementation Conventions" (`material_ui` import, passing state, chart coordinates, how to write tests, relation between `dev_config/` and `.claude/`, etc.).
- Git hooks (`3f71fcd`): `dev_config/git/hooks/pre-commit` and `pre-merge-commit` run `scripts/check.sh` before every commit / merge and cancel it on failure; enabled by `scripts/install_dev_config.sh` setting `core.hooksPath` (enabled locally). Install script comments changed to English.
- Security review (branch relative to `main`): nothing to fix. `/security-review` could not run directly because the repo has no remote (no `origin/HEAD`), so the same scope was checked by hand.
- `feature/new-analyze-feature` merged into `develop` with `--no-ff` (`2fc57e1`), and `feature/dev-setup` branched from `develop`.

**Status**
- Current branch `feature/dev-setup`; `develop` at `2fc57e1`, `main` still at `1125c86`.
- `scripts/check.sh` passes: zero analyzer issues, all 37 tests pass (run by the pre-merge-commit hook during the merge).
- MACD has not been used in a browser or on an Android device yet.
- No git remote configured yet.

**Next**
1. `flutter run -d web-server --web-port 8080` and try the MACD sub-pane (drag, zoom, long-press crosshair, parameter changes).
2. Once confirmed, merge `develop` into `main`.
3. Delete the merged `feature/new-analyze-feature` if no longer needed; push `main` and `develop` after configuring a remote.
4. Next feature candidates: WebSocket live updates (`CLAUDE.md` roadmap item 1) or volume / Bollinger Bands / RSI.

## 2026-11-19 Volume / RSI sub-panes, handoff note check before merging

**Done**
- `feature/rsi-volume` (merged into `develop`, `f889718`; this rule did not exist yet, recorded here afterwards):
  - `lib/indicators/rsi.dart` (Wilder smoothing), `formatVolume()` (K/M/B); `RsiConfig`, `VolumeConfig` settings and persistence.
  - The chart can stack several sub-panes (sealed `SubPane`: `VolumePane`, `RsiPane`, `MacdPane`), top to bottom volume → RSI → MACD, sharing scrolling, zoom and crosshair; sub-panes take 30% in total for one and 50% for two or more.
  - Indicator sheet adds switches and parameters for volume (moving average period, default 20) and RSI (period, default 14); 22 new tests (59 in total).
  - `CLAUDE.md` workflow item 6: `.dart` files are always changed with Edit / Write. Reason: files written to `/mnt/e` by Bash are not seen by the VS Code Dart analysis server, the Problems panel shows non-existent errors, and F5 reports them as build errors (`Dart: Restart Analysis Server` recovers).
- `feature/session-log-rule` (this branch, `888cf78`):
  - Rule: before a branch is merged back into `develop`, its handoff note in this file must be written and committed on that branch.
  - `dev_config/git/hooks/check_session_log.sh`: a merge into `develop` is cancelled when the merged branch did not change this file. `pre-merge-commit` runs before `MERGE_HEAD` exists, so the branch comes from `GIT_REFLOG_ACTION`; `git commit` after resolving conflicts uses `MERGE_HEAD`. Six scenarios verified in a temporary clone.
  - `install_dev_config.sh` sets `branch.develop.mergeOptions=--no-ff` (fast-forward merges run no hooks).

**Status**
- This branch `feature/session-log-rule` is ready to merge into `develop`; `main` still at `1125c86`.
- `scripts/check.sh` passes: zero analyzer issues, all 59 tests pass.
- The volume, RSI and MACD sub-panes have not been used in a browser or on an Android device yet.
- Merged but not deleted branches: `feature/new-analyze-feature`, `feature/dev-setup`, `feature/rsi-volume`.

**Next**
1. Press F5 (Web) and try the three sub-panes: drag, zoom, long-press crosshair, parameter changes, and the layout with all three open.
2. Once confirmed, merge `develop` into `main`.
3. Delete the merged feature branches; push `main` and `develop` after configuring a remote.
4. Next feature candidates: WebSocket live updates (`CLAUDE.md` roadmap item 1) or Bollinger Bands.
5. Consider moving the working directory into the WSL file system (`~/projects/fin_chart`) to avoid the file watching problems of `/mnt/e`.

## 2026-11-19 Branch cleanup, develop merged into main, --no-ff for main

**Done**
- Deleted the merged feature branches: `feature/new-analyze-feature`, `feature/dev-setup`, `feature/rsi-volume`, `feature/session-log-rule`.
- `develop` merged into `main` with `--no-ff` (`cdffaae`), `scripts/check.sh` passed before the merge; `main` now has the MACD / RSI / volume sub-panes and all development workflow settings.
- `feature/main-no-ff` (this branch, `f827a41`): `install_dev_config.sh` sets `mergeOptions=--no-ff` for both `develop` and `main`, so a `develop` → `main` merge also always creates a merge commit and runs the hooks; verified in a temporary repo that a plain `git merge` creates a merge commit. `CLAUDE.md` updated accordingly.

**Status**
- This branch `feature/main-no-ff` is ready to merge into `develop`; `main` at `cdffaae`.
- `scripts/check.sh` passes: zero analyzer issues, all 59 tests pass.
- The three sub-panes still have not been used in a browser or on an Android device (already merged into `main`).

**Next**
1. Press F5 (Web) and try the three sub-panes; on problems open a `feature/` branch, fix, and merge back into `develop` and `main` per the workflow.
2. After merging this branch, merge `develop` into `main` again if needed and delete `feature/main-no-ff`.
3. Push `main` and `develop` after configuring a remote.
4. Next feature candidates: WebSocket live updates (`CLAUDE.md` roadmap item 1) or Bollinger Bands.
5. Consider moving the working directory into the WSL file system (`~/projects/fin_chart`).

## 2026-11-19 develop follows main automatically after a merge into main

**Done**
- Deleted the merged `feature/main-no-ff`; `develop` merged into `main` (`3615957`), and a merge without `--no-ff` still created a merge commit, confirming that `branch.main.mergeOptions` works.
- `feature/sync-develop-after-main` (this branch, `c68afd5`):
  - Problem: merges into `main` always use `--no-ff`, so `main` gets an extra merge commit, `develop` falls behind, and the graph shows two diverging lines.
  - `dev_config/git/hooks/sync_develop.sh` (called by the new `post-merge` and `post-commit`): after a merge commit on `main`, when `develop` is an ancestor of `main`, fast-forward `develop` to `main` (`git update-ref` with the old value checked), without new commits or deleted branches; `develop` is left alone when it has unreleased commits.
  - Four scenarios verified in a temporary clone: a normal release, next feature round → release, release with conflicts (`post-commit`), a hotfix merged into `main` (`develop` untouched).
  - `CLAUDE.md` and `install_dev_config.sh` updated accordingly.

**Status**
- This branch is ready to merge into `develop`; `develop` is currently two merge commits behind `main` (the two earlier releases).
- `scripts/check.sh` passes: zero analyzer issues, all 59 tests pass.
- The three sub-panes still have not been used in a browser or on an Android device.

**Next**
1. Merge `develop` into `main` and confirm the hook makes `develop` and `main` point at the same commit; then delete `feature/sync-develop-after-main`.
2. Press F5 (Web) and try the three sub-panes.
3. Push `main` and `develop` after configuring a remote.
4. Next feature candidates: WebSocket live updates or Bollinger Bands.
5. Consider moving the working directory into the WSL file system (`~/projects/fin_chart`).

## 2026-11-19 Bollinger Bands

**Done**
- `feature/bollinger-bands` (this branch, `b8eccd4`):
  - `lib/indicators/bollinger.dart`: `bollinger()` → `BollingerResult` (middle band SMA, upper / lower band ± k · population standard deviation), a pure function with unit tests.
  - `lib/models/bollinger_config.dart`: enabled, period 2–999 (default 20), multiplier 0.1–10 (default 2); `SettingsStore` gains the `bollinger` key, and `AppState.setBollinger()` validates, notifies and saves following the existing pattern.
  - Chart: new `ChartBand` (upper / middle / lower band + fill, drawn behind the candles); the price range includes the bands; the legend shows `BB(20, 2)` with upper / middle / lower values.
  - Indicator sheet adds a Bollinger Bands (price pane) section: switch, period, multiplier (at most two decimals); invalid input shows an error and leaves the settings unchanged.
  - Tests: indicator values, AppState behavior and persistence, widget switch and reconfiguration flow. `CLAUDE.md` architecture and indicator list updated.

**Status**
- This branch is ready to merge into `develop`; `develop` and `main` are both at `2d45d0d`.
- `scripts/check.sh` passes: zero analyzer issues, all 72 tests pass.
- Bollinger Bands and the three sub-panes have not been used in a browser or on an Android device yet.

**Next**
1. Press F5 (Web) and try Bollinger Bands and the sub-panes.
2. Merge `develop` into `main` if needed and delete `feature/bollinger-bands`.
3. Next feature candidate: WebSocket live updates (`CLAUDE.md` roadmap item 1).
4. Push `main` and `develop` after configuring a remote; consider moving the working directory to `~/projects/fin_chart`.

## 2026-11-19 Design-first rule and UML design documents

**Done**
- `feature/design-docs-rule` (this branch, `e119d09`):
  - `CLAUDE.md` gains "Design First": new features or structural changes start with `docs/design/<topic>.md` covering background, requirements, a comparison of at least two options with the reason for the choice, impact and test plan, plus Mermaid component, flow and class diagrams (inheritance and dependencies); summarize the design to the user before implementing, and update the document first when they diverge. Workflow step 0 added.
  - `docs/design/_template.md` (template), `docs/design/README.md` (index), `docs/design/architecture.md` (overall architecture of the current `develop`: component diagram, 4 flow diagrams, 3 class diagrams, stored data).
- Another branch, `feature/cvd-delta`, has the design documents for Delta/CVD and the pane order written after the fact; the overall architecture is updated there after this branch is merged.

**Status**
- This branch is ready to merge into `develop`; documents only.
- `scripts/check.sh` passes: zero analyzer issues, all tests pass (the 72 of `develop`).
- The Mermaid diagrams have not been rendered yet; preview them after installing "Markdown Preview Mermaid Support" in VS Code.

**Next**
1. Merge `develop` into `feature/cvd-delta`, update `architecture.md` and the design document index there, write the handoff note, and merge back into `develop`.
2. Preview all Mermaid diagrams and fix any syntax that fails to parse.
3. Press F5 (Web) and try Bollinger Bands, Delta/CVD and pane ordering.

## 2026-11-19 Volume Delta / CVD and pane order

**Done**
- `feature/cvd-delta` (this branch):
  - `7643e7a` Delta/CVD: parses column 10 of the Binance klines, the taker buy volume (`Candle.takerBuyVolume`); `volumeDelta()` (2 · taker buy volume − volume), `cumulativeDelta()` (optional UTC daily / weekly reset). One sub-pane draws the red/green Delta histogram and the yellow CVD line, each scaled separately, with the right axis labeling CVD; `DeltaConfig` and `CvdConfig` are switched and saved separately. CVD was first wickless candles and became a connected line in the Delta sub-pane at the user's request.
  - `7643e7a` Pane order: the `ChartPane` (price / volume / delta / rsi / macd) order is saved in `paneOrder`; the indicator sheet's pane order section moves panes up / down, the price pane included; `PaneLayout` computes the pane positions and `CandleChart.pricePaneIndex` holds the price pane position.
  - `afe4548` Design documents written after the fact: `docs/design/volume-delta-cvd.md`, `pane-order.md`; after merging `develop`, `architecture.md` and the index were updated.
- Verification: a temporary golden test rendered the Delta + CVD sub-pane with the price pane in the middle (the test file was deleted).

**Status**
- This branch has `develop` merged in (with the design-first rule) and is ready to merge back into `develop`.
- `scripts/check.sh` passes: zero analyzer issues, all 105 tests pass.
- Delta/CVD and pane ordering have not been used with real data in a browser or on an Android device; the Mermaid diagrams have not been previewed.

**Next**
1. Press F5 (Web) and check the Delta/CVD values and the ordering with BTCUSDT.
2. Preview the Mermaid diagrams in `docs/design/` in VS Code and fix any syntax that fails to parse.
3. Merge `develop` into `main` if needed and delete `feature/cvd-delta` and `feature/design-docs-rule`.
4. Next feature (design first): WebSocket live updates, or an evaluation of a per-price footprint (`aggTrades`).

## 2026-11-19 Chart disappears after a web reload (fix)

**Done**
- `fix/web-reload-blank-chart` (this branch, `cda9b00`):
  - Cause one (app): the chart was opened with an anonymous `MaterialPageRoute`, so the URL stayed `/` and a reload could only rebuild the home page. New `lib/routing/app_routes.dart` (`AppRoute`: `HomeRoute` `/`, `ChartRoute` `/chart/<SYMBOL>?interval=<iv>`); `FinChartApp` builds the pages and the initial stack (home + chart) from the URL, `WatchlistScreen` uses `pushNamed`, and `ChartScreen` gains `initialInterval` and updates the URL with `routeInformationUpdated(replace: true)` when the interval changes.
  - Cause two (tooling): the VS Code debug configuration starts `flutter run --start-paused`, so after a browser reload the new instance stops before `main()` and the page is white. Confirmed through the VM Service that the isolate is `PauseStart` and that the chart is restored after sending `resume`. `dev_config/vscode/launch.json` gains a default "Web (no debugging, reload-safe)" configuration (`noDebug: true`), and the debug configuration was renamed to remind to use Ctrl+Shift+F5.
  - Documents: `docs/design/web-route-restore.md` (decision log covering both causes), `architecture.md` routing update; `CLAUDE.md` gains the branch naming rule (`feature/xxx-yyy-zzz`, `fix/xxx-yyy-zzz`), the navigation convention and the instructions for running the web build from VS Code.
  - Tests: 9 URL parsing tests, 3 widget flows (start from a chart URL, invalid URL, URL follows opening the chart and switching the interval).

**Status**
- This branch is ready to merge into `develop`.
- `scripts/check.sh` passes: zero analyzer issues, all 117 tests pass.
- headless Chrome (without `--start-paused`) verified that a reload restores the chart and interval; the user still needs to confirm with the new "no debugging" configuration in VS Code.

**Next**
1. In VS Code choose "fin_chart: Web (no debugging, reload-safe)" and confirm that browser reloads work.
2. Merge `develop` into `main` if needed and delete `fix/web-reload-blank-chart`.
3. Preview the Mermaid diagrams in `docs/design/`; consider a git hook that checks branch names.
4. Next feature (design first): WebSocket live updates.

## 2026-11-20 Spec Kit integration, English-only repository

**Done**
- `001-spec-kit-integration` (this branch; design in `specs/001-spec-kit-integration/design.md`, decisions D1–D13 confirmed with the user):
  - Spec Kit 1.4.3 installed with the Claude integration (14 `speckit-*` skills) and the `git` extension (branches `NNN-slug`, auto-commit off).
  - Constitution `.specify/memory/constitution.md` 1.0.0: Design First, Testability First, Never Weaken Checks, Minimal Dependencies, Development Workflow, Transition Period.
  - Template overrides in `.specify/templates/overrides/`: plan (Constitution Check gates, mandatory Design Delta, Flutter defaults), tasks (tests first, `scripts/check.sh` closes every phase, fixed documentation / handoff phase), legacy design and format comparison templates for the transition period.
  - Documents moved: `docs/design/architecture.md` → `specs/architecture.md`, the three legacy designs → `specs/legacy/`, index → `specs/README.md`; `docs/design/` removed.
  - `scripts/install_dev_config.sh` mirrors `dev_config/` into `.claude/` and `.vscode/` with rsync (dry-run list, confirmation, deletes extra files; preserves `.claude/settings.local.json` and `.claude/worktrees/`; refuses to run when Spec Kit skills were not synced). New `scripts/speckit_sync.sh` pulls `speckit-*` skills into `dev_config/claude/skills/` and writes `dev_config/speckit-version`.
  - New `scripts/check_language.sh` in `scripts/check.sh` and the pre-commit hook: rejects CJK text outside `lib/`, `test/` and Spec Kit generated files.
  - Everything outside `lib/` and `test/` translated to English: `CLAUDE.md` (rewritten for the spec-driven workflow and `NNN-slug` branches), `README.md`, specs, this log (all earlier entries), scripts, hooks, VS Code tasks / launch names, `pubspec.yaml` description, `bootstrap.sh` (now also installs uv and the Spec Kit CLI).
- Verification: install script scenarios in a scratch copy (extra files deleted, preserve list kept, "no" changes nothing, second run reports nothing, unsynced or upgraded skills abort); `speckit_sync.sh` removes stale `speckit-*` and keeps other skills; overrides resolve via `specify preset resolve`; next feature number is `002`; language check fails on a new CJK file.

**Status**
- Branch `001-spec-kit-integration`, not committed yet; `develop` and `main` at `98e6b34`.
- `scripts/check.sh` passes: zero analyzer issues, all 117 tests pass, language check passes.
- Mermaid diagrams in the moved and new documents not previewed yet. `/speckit-*` skills appear in Claude Code after a session restart.

**Next**
1. Commit this branch and merge it into `develop`; restart the Claude Code session so the new skills and hook texts load.
2. Preview the Mermaid diagrams in `specs/` in VS Code.
3. `002-english-source-text` via `/speckit-specify` (first transition feature: write `legacy-design.md` and `format-comparison.md` too); then narrow the language check to include `lib/` and `test/`.
4. `003-i18n-language-setting`: `flutter_localizations` + `intl`, zh-Hant default and en, in-app selector in the watchlist app bar menu.

## 2026-11-20 English source text (feature 002, first Spec Kit feature)

**Done**
- `002-english-source-text` (this branch), the first feature run through the full Spec Kit flow (specify → plan → transition documents → tasks → analyze → implement), 42 tasks:
  - US1: 44 Chinese comment lines in 12 files (11 in `lib/`, `test/indicators/moving_average_test.dart`) translated to English, following the glossary in `specs/002-english-source-text/research.md` (Decision 6).
  - US2: 29 test names in 4 test files and the two `ArgumentError` messages in `lib/indicators/moving_average.dart` translated.
  - US3: `scripts/check_language.sh` now scans `lib/` and `test/`; the 81 user-visible Chinese lines are tolerated through the line-level allow list `scripts/language_allowlist.txt` (78 entries, `path<TAB>trimmed line`); unlisted, edited, stale, malformed and duplicate entries fail. New `scripts/test_check_language.sh` (11 cases in throwaway repositories) runs in `scripts/check.sh`.
  - Documents: `CLAUDE.md` (language check scope, allow list rules, commands, conventions, roadmap), decision log entry in `specs/001-spec-kit-integration/design.md` (file-level allow list replaced by line-level), `specs/README.md`. `specs/architecture.md`: no change (no app component, flow, class or stored data change).
  - Transition period (feature 1 of 3): `legacy-design.md` and a detailed `format-comparison.md`. Verdict: Spec Kit predicted all 20 changed files and needed decisions; the legacy format found the malformed-entry test case and questioned the spec's UI-text premise; `/speckit-analyze` found 9 issues (1 HIGH), all fixed before implementation, none caught by the legacy document.
- Verification: user-visible lines compared with a baseline after US1 and US2 (identical, 81 lines); diffs contain only comments, test names and the two messages; the guard tests failed 11/11 against the old script and pass 11/11 now; quickstart steps 1–6 pass; the language check plus its tests take about 0.5 s.

**Status**
- Branch `002-english-source-text`, not committed yet; `develop` and `main` at `9484f02`.
- `scripts/check.sh` passes: zero analyzer issues, all 117 tests pass, language check (81 tolerated lines / 78 entries) and the 11 language-check tests pass.
- The only Chinese left in `lib/` and `test/` is the user-visible text in the allow list.

**Next**
1. Commit this branch and merge it into `develop` (then `main` if wanted).
2. `003-i18n-language-setting` via `/speckit-specify` (transition feature 2 of 3): `flutter_localizations` + `intl` ARB files, zh-Hant default and en, in-app language selector in the watchlist app bar menu; it removes every allow list entry and deletes `scripts/language_allowlist.txt`.
3. At the end of the transition, decide on the candidate plan template changes listed in `specs/002-english-source-text/format-comparison.md` (carry spec edge cases into the design, counts in one place, flow diagrams for non-trivial algorithms).
4. Preview the Mermaid diagrams in `specs/` in VS Code.

## 2026-11-21 Localized UI text and language setting (feature 003)

**Done**
- `003-i18n-language-setting` (this branch), transition feature 2 of 3, full Spec Kit flow: specify → plan → transition documents → tasks → analyze (15 findings, 1 CRITICAL: design confirmation not recorded; all fixed, second run clean) → implement, 43 tasks in phases committed separately (`354c503` US1, `e9ca82b` US2, `69bbca7` US3, plus documentation).
  - Foundation: `tool/language_scan.dart`, a hand-written Dart lexer that classifies CJK as comment / text / code (nested block comments, single/double/triple-quoted and raw strings, `$name` and `${ }` interpolation), 25 unit tests in `test/tool/`; wired into `scripts/check_language.sh`. `AppLanguage` (`zh-Hant` / `en`), abstract `AppStrings` with `AppStringsZhHant` and `AppStringsEn`, a `LocalizationsDelegate` and `appLocale()`; `MarketDataException` now carries `kind` / `detail` / `statusCode`.
  - US1: every user-visible text comes from `AppStrings`; `MaterialApp` uses `zh-Hant` with Traditional Chinese Material texts; `ChartPane.label` and `CvdConfig.label` removed; screens keep error objects and render them with `errorText()`; the indicator sheet stores validation errors as values. Tests read Chinese expectations from `AppStringsZhHant()`, so no test contains CJK.
  - US2: `language` setting (`SettingsStore`, `AppState.setLanguage()`), `FinChartApp` follows it through a `ListenableBuilder`; watchlist app bar menu with a language dialog (each language named in its own language, current one checked).
  - US3: `scripts/language_allowlist.txt` and its rules deleted; CJK is accepted only in string literals of `lib/l10n/app_strings_zh_hant.dart`; `scripts/test_check_language.sh` rewritten (12 cases).
  - Documents: `specs/architecture.md` (strings layer, components, startup and "Changing the language" flows, class diagrams, stored data, decision log), `CLAUDE.md` (language check scope, commands, architecture tree, "User-visible text" convention, tests, roadmap), `specs/README.md`; `format-comparison.md` verdict and `legacy-design.md` decision log.
- Verification:
  - Wording comparison (T024): a throwaway script (`.dev/003-wording-compare.py`, not committed) found all 71 Chinese fragments of the allow list baseline in the Traditional Chinese resource, 0 missing; a probe with one changed word was reported.
  - Key parity: removing `noData` from `AppStringsEn` gives the analyzer error "Missing concrete implementation"; restored.
  - Layout: the 360 px English test passes; a probe with an over-long `apply` text made it fail with "RenderFlex overflowed", so the test does detect overflow.
  - Language check probe: an untracked `lib/language_probe.txt` with one CJK character fails the check with its path and line.
  - Implementation surprises (each fixed in one round): `tester.pageBack()` only finds the English back tooltip (new `tapBack()` helper); the MACD period range starts at 1 (test uses `MacdConfig.minPeriod`); a full-width colon in `plan.md` was caught by the language check.

**Status**
- Branch `003-i18n-language-setting`; feature commits on the branch, this note and the documentation in the final commit; not merged yet. `develop` and `main` at `34709a5`.
- `scripts/check.sh` passes: zero analyzer issues, all 177 tests pass (117 before the feature), language check passes (CJK only in the text resource), 12 language-check tests pass.
- Not done by hand yet: the web walkthrough (quickstart step 4) in a browser; the widget tests cover switching, restart, chart-page reload and 360 px layout. Mermaid diagrams in `specs/architecture.md` not previewed.

**Next**
1. Try the language switch in the browser ("Web (no debugging, reload-safe)"), then merge `003-i18n-language-setting` into `develop` (and `main` if wanted).
2. Third and last transition feature (Constitution "Transition Period"); after it, decide on the legacy format and the plan template candidates (Mermaid flow diagram for each state change or non-trivial algorithm; carry spec edge cases into the design; counts in one place).
3. Roadmap item 1: live updates over WebSocket.
4. Optional: reconsider ARB files once `flutter gen-l10n` supports `material_ui` (research Decision 1).

## 2026-11-21 Development guardrails (feature 004)

**Done**
- `004-dev-guardrails` (this branch), transition feature 3 of 3, full Spec Kit flow: specify → plan (owner decisions: report added `skip:` markers too; keep the 30-letter threshold) → transition documents → tasks → analyze (7 findings, 2 MEDIUM; second round 2 LOW; all fixed or recorded) → implement, 27 tasks: `2c0aaed` + `a67a02e` US1, `671882a` US2, `405f788` US3, plus documentation.
  - US1: `UserPromptSubmit` hook `prompt_language_reminder.sh` adds a one-line "Response Language" reminder to every turn; `Stop` hook `stop_reply_language.sh` → `tool/reply_language.dart` sends a final reply whose prose (code, paths, identifiers removed) has no Han ideograph and at least 30 Latin letters back once; already sent back, unreadable input or missing `dart` always pass. 21 tests (verdicts, Stop hook I/O, both wrappers). Installed into `.claude/` by `scripts/install_dev_config.sh`.
  - US2: `tool/assertion_report.dart` + `scripts/assertion_report.sh`: assertions and test cases under `test/` changed or removed since the merge-base with `develop` (working tree included), and added `skip:` markers, with old content; `scripts/check.sh` prints it last with a report-only result line, its exit code unchanged; log `.dev/logs/assertions-latest.log`. 30 tests, 10 of them end to end in throwaway git repositories.
  - US3: `CLAUDE.md` rules with reasons: every Edit / Write leaves a Dart file analyzable (workflow step 6); a check task is done only after its own run (step 2); temporary files only in the session scratchpad or `.dev/` (Implementation Conventions).
  - Documents: `specs/architecture.md` (development checks subgraph, decision log), `CLAUDE.md` (hooks paragraph, commands, logs, architecture tree), `specs/README.md` row Implemented; `format-comparison.md` filled in with the verdict and the end-of-transition recommendation; `legacy-design.md` decision log.
- Verification: quickstart section 2 (four Stop hook outputs), section 4 (a temporary assertion change and `skip: true` in `test/util/format_test.dart` were listed as 2 items while `check.sh` exited 0, then reverted; report in 0.44 s; on `develop`, checked in a temporary worktree in the scratchpad, "no feature branch to compare") and section 5 (the three rules found by `grep`). The reminder line appears in every turn of the resumed session.
  - Implementation surprises: the Stop wrapper's fixed `../..` pointed to `dev_config/` in the tests (contract corrected first, the wrapper now walks up to `scripts/_env.sh`); git hunk alignment can label a deleted test case `changed` (fixture adjusted without changing the expected items, recorded as a known limitation); `tee | head` in `check.sh` risked truncating the report (now reads the log); one edit used `utf8` before its import, the lapse the US3 rule addresses.

**Status**
- Branch `004-dev-guardrails`; feature commits on the branch, this note and the documentation in the final commit; not merged yet. `develop` at `3931c2f` (003 merged), `main` at `34709a5`.
- `scripts/check.sh` passes: zero analyzer issues, all 228 tests pass (177 before the feature), language check and the 12 language-check tests pass; assertion report: none changed, removed or skipped.
- Quickstart section 3 passed, run by the owner in a new session: `/hooks` lists both hooks; an English-only reply was sent back once, rewritten in Traditional Chinese, and the turn ended. All 27 tasks are done.

**Next**
1. Merge `004-dev-guardrails` into `develop` (and `main` if wanted).
2. End of the transition period: the constitution amendment proposed in the 004 `format-comparison.md` Verdict (stop writing `legacy-design.md` / `format-comparison.md`; require a Mermaid flow diagram in `plan.md` for each state change or non-trivial algorithm; update `CLAUDE.md`). Needs the owner's approval through `/speckit-constitution`. Also fix the "narrow" / "widen" wording of Constitution III noticed during the 003 analysis.
3. Roadmap item 1: live updates over WebSocket.

## 2026-11-23 Live updates and empty area right of the newest candle (feature 005)

**Done**
- `005-live-updates` (this branch), roadmap item 1, full Spec Kit flow with both design formats: specify → plan → transition documents → tasks → analyze (first run 0 CRITICAL / 2 HIGH / 4 MEDIUM / 7 LOW, second run 2 LOW; all fixed, documents committed in `44f7875`) → implement.
  - Data: `MarketRepository.watchCandles()` / `watchPrices()` returning `Stream<LiveEvent<T>>` (`LiveUpdate`, `LiveStatusChanged`, `LiveResumed`); `LiveConnection` (waits 1 → 30 s, quiet replacement after 60 s of silence, `LiveResumed` after every reconnect) over `package:web_socket` (the only new dependency); `binance_stream.dart` (combined stream URI, kline / miniTicker parsers); pure `candle_merge.dart`.
  - State: `CandleFeed` / `PriceFeed` own loading, buffering during fetches, request ids, catch-up and pause / resume; `ChartScreen` / `WatchlistScreen` own one feed each; the watchlist is live only while its route is current and the app is visible, the chart while the app is visible.
  - Chart: pure `ChartViewport` (clamp, pan, zoom, `follow`, `indexAt`); `CandleChart.viewResetCount` resets the view only on loads; negative offset down to `-visible / 2` gives the empty area (only grid lines; no crosshair candle there).
  - UI: not-live indication (`Icons.cloud_off`, `Key('live-offline')`, `AppStrings.liveReconnecting`) on both pages.
  - Tests: `FakeRepository` moved to `test/support/` with `enableLive()`, gates, call log; new tests for merge, parsers, connection (on the `testWidgets` clock), both feeds, viewport, and four widget groups (live watchlist, connection, empty area, live chart).
  - Documents: `specs/architecture.md` (components, principles, loading / live update / reconnect flows, painting, class diagrams, decision log), `CLAUDE.md` (architecture tree, async loading and live data, chart coordinates, tests, market data, roadmap), `specs/README.md` row; `format-comparison.md` Effort and Verdict, `legacy-design.md` revisions and decision log.
  - US5 (added by the owner on 2026-11-23): `scripts/emulator.sh` starts the platform's emulator (WSL → the Windows SDK's `emulator.exe`, found through the Windows `ANDROID_HOME`; Linux → the Linux SDK's, after checking the emulator package, an AVD and `/dev/kvm` access), only starts it (no adb link), reports every missing part with its fix and installs nothing; contract `contracts/emulator-script.md`; `scripts/test_emulator.sh` (20 cases with fake SDKs) runs in `scripts/check.sh`. Verified on the owner's machine: `--list` shows `Pixel_API_36`, a start returns at once and `emulator.exe` / `qemu-system-x86_64.exe` keep running after the shell ends.
  - US5 revision (owner decision B, 2026-11-23): F5 in VS Code launched the web app in debug mode because the Android launch configuration had no `deviceId` and WSL's `adb` cannot see the Windows emulator (it listens on Windows' `127.0.0.1`, WSL uses NAT). Now WSL uses the Linux emulator of `~/Android/Sdk` through WSLg (`-gpu swiftshader_indirect`); `--wait` starts it unless one runs and waits for `sys.boot_completed`; launch configuration "fin_chart: Android emulator (debug)" (`deviceId: "emulator"`, pre-launch task "Android: start the emulator and wait"); `--windows` keeps the Windows emulator for viewing; the script also reports system libraries the emulator misses; Windows environment variables are read through PowerShell with UTF-8 (the owner's user name broke the `cmd.exe` output). Installed by the assistant: `emulator` 37.3.10, `system-images;android-36;google_apis;x86_64`, AVD `Pixel_API_36` (pixel_7). 35 script tests.
  - Physical device (owner request, 2026-11-23): separate launch configuration "fin_chart: Android device (debug; ...)" with `deviceId: "${command:flutter.getSelectedDeviceId}"` and the pre-launch check `scripts/android_device.sh --check` (stops unless the status bar selects a ready phone); `scripts/android_device.sh` lists phones, pairs / connects for wireless debugging (address remembered), attaches USB through usbipd-win (not installed on the owner's machine), reports `unauthorized` / `no permissions` / `offline` with fixes; contract `contracts/android-device-script.md`; 30 tests in `scripts/test_android_device.sh`, run by `scripts/check.sh`.
  - Implementation surprises: only the symbol part of Binance stream names is lower case; awaiting a stream cancel future inside `LiveConnection` hangs on the `testWidgets` clock (bisected, fixed, rule in `CLAUDE.md`); widget tests need `pumpAndSettle()` after a pushed event; three edits split an import from its first use (each fixed in the next edit).

**Status**
- Branch `005-live-updates`, all work committed (`44f7875` documents, `7b64217` feature, `38a5b57` android/, `d0b4025` tools and documents, plus this note); merged into `develop` with `--no-ff` right after this note. `develop` and `main` were at `ea41f23` before the merge.
- `scripts/check.sh` passes: zero analyzer issues, all 329 tests pass (228 before the feature), language check and its tests pass, the 35 emulator and 30 device script tests pass; assertion report: none changed, removed or skipped.
- `flutter build web` and `flutter build apk --debug` pass. `android/` was missing from the repository; on the owner's decision it was generated with `flutter create --platforms=android --org com.example --project-name fin_chart .`: the generated `test/widget_test.dart` was deleted, the generator's `android/**` analyzer exclude first reverted, then kept with the owner's approval because Flutter's analysis options migration adds it again on every `flutter pub get` (no opt-out; `android/` has no Dart code), `.metadata` kept, `INTERNET` added to the main manifest (release builds). T058 done.
- Manual validation done by the owner on 2026-11-23 and reported as complete: T074 (one-time setup and F5 on the Linux emulator), T082 (F5 on a physical phone), T059 (quickstart section 2 on the web, section 3 on Android). All 83 tasks are done.

**Next**
1. Merge `develop` into `main` if wanted.
2. On a new machine, the one-time emulator setup: `scripts/emulator.sh --dry-run` prints what is missing (`libpulse0`, the `kvm` group, ...).
3. The previous note's Next item 2 is outdated: constitution v1.0.1 fixed the Principle III wording, and the owner kept the transition format for now; the 005 `format-comparison.md` Verdict recommends Spec Kit as the only authoritative format again.
4. Roadmap (renumbered): more indicators; indicator settings and visible range per symbol / interval.
5. Reply-language guardrails for text outside the final reply (proposed to the owner on 2026-11-23 after `AskUserQuestion` questions and messages between tool calls were written in English): a `PreToolUse` hook on `AskUserQuestion`, a `PostToolUse` check of new assistant text from the transcript, the Stop hook checking the whole turn, optionally Bash descriptions, and a `CLAUDE.md` rule for visible thinking; as `006` through `/speckit-specify` after 005. Also proposed there: a pre-commit report of `pubspec.lock` changes without a matching `pubspec.yaml` change (after 005 committed an unintended transitive `jni` 1.1.2 → 1.2.1 that `flutter pub get` resolves back to 1.1.2; reverted on `develop` on 2026-11-23 with the owner's approval, without a Spec Kit branch).

## 2026-11-23 Reply-language guardrails beyond the final reply, lock file report (feature 006)

**Done**
- Constitution v1.1.0 (amended on 2026-11-23, uncommitted on this branch): the dual design documents (`legacy-design.md`, `format-comparison.md`) are required permanently for every feature; templates in `.specify/templates/overrides/` and `CLAUDE.md` updated accordingly.
- `006-reply-language-guards` (this branch), full Spec Kit flow with both design formats: specify → plan (owner decision: readable thinking is judged too, research Decision 7) → dual design documents → tasks → analyze (findings not recorded) → implement, 42 tasks in 7 phases.
  - Phase 1 probe: `PreToolUse` fires for `AskUserQuestion` and `Bash` with `tool_input`; the text before a tool call is in the transcript when its `PostToolUse` runs; hook changes load at session start.
  - US1: `PreToolUse` (`AskUserQuestion|Bash`, `pre_tool_language.sh`, `--hook pre-tool`) denies an English question with choices once per identical input (hash in `.dev/hooks/<session_id>.json`).
  - US2: `PostToolUse` on every tool (`post_tool_language.sh`, `--hook post-tool`) reads the transcript from the stored byte offset (`tool/transcript.dart`) and reports English text and readable English thinking since the last step (at most 3 passages of 120 characters); the Stop hook judges every text of the turn (at most 5 passages) and keeps the 004 reason when only the final reply is English, the 004 behavior when the transcript is unreadable.
  - US3: `tool/lock_report.dart` + `scripts/lock_report.sh`: package versions of `pubspec.lock` against `HEAD` and whether `pubspec.yaml` changed; `scripts/check.sh` prints it after the assertion report as a report-only line (`.dev/logs/lock-latest.log`).
  - US4: an English Bash `description` (at least 10 letters) is denied once.
  - Documents: `specs/architecture.md` (development checks subgraph, decision log), `CLAUDE.md` (Response Language incl. visible thinking, the four language hooks, commands, logs, tree), `specs/README.md` row, `format-comparison.md` (scope, effort, measured hook times, manual validation, Verdict: Spec Kit predicted better), `legacy-design.md` decision log.
  - Two edits again split a use from its definition (`reply_language.dart` import, `_descriptionDenyReason`); each fixed in the next edit, analyzer clean afterwards.

**Status**
- Branch `006-reply-language-guards`, all work committed (`73c0730` feature, plus the T040 results and this note); not merged; `develop` and `main` at `877ae07`.
- `scripts/check.sh` passes: zero analyzer issues, all 388 tests pass (355 before the feature), language check and its tests pass, emulator and device script tests pass; assertion report: none changed, removed or skipped; lock file report: no change.
- Hooks installed with `scripts/install_dev_config.sh -y`; the `PostToolUse` language hook takes effect in a new session.
- Measured on a 12 MB transcript: `--hook post-tool` 0.33 s on the first run of a session, 0.23 s afterwards; Stop mode 0.31 s (goal ≤ 0.5 s).
- T040 (manual validation) done: quickstart section 2 steps 1–6 all observed. Steps 1, 2, 4, 5 and 6 in the implementing session; step 3 (the per-step `PostToolUse` report) after the session was resumed, because hooks added mid-session load only at session start. All 42 tasks are done.

**Next**
1. Merge `006-reply-language-guards` into `develop` (and `main` if wanted).
2. Roadmap item 2, chosen by the owner on 2026-11-23: indicator settings and visible range remembered per symbol / interval, as `007` through `/speckit-specify` on `develop`.
3. Optional (Verdict of `format-comparison.md`): a shorter legacy document for tooling features would need a constitution amendment.

## 2026-11-24 Indicator settings and visible range per symbol / interval (feature 007)

**Done**
- `006-reply-language-guards` was merged into `develop` (`0773b87`) before this branch started.
- `007-per-symbol-settings` (this branch), roadmap item 2, full Spec Kit flow with both design formats: specify → clarify → plan → dual design documents → tasks → analyze (round 1: 10 findings, 1 HIGH, 4 MEDIUM, 5 LOW, all fixed) → implement, 40 tasks in 6 phases.
  - Foundational: `IndicatorSetup` (`lib/models/indicator_setup.dart`, all indicator settings of one symbol, versioned JSON) and `ChartKey` / `RememberedView` (`lib/models/remembered_view.dart`); `SettingsStore` keys `defaultSetup`, `setup.<SYMBOL>`, `view.<SYMBOL>.<interval>`; the legacy indicator keys are only read (as the default setup while `defaultSetup` is absent), never written or deleted.
  - US1 (MVP): each chart (symbol + interval) comes back the way it was left. `ChartViewport.remember()` / `restore()` (by the start time of the last candle in view, or at the newest candle with the empty area); `CandleChart.initialView` applied on every `viewResetCount` change, `onViewChanged` at the end of a drag / pinch and per wheel zoom step; `ChartScreen._saveView()` ignores views while loading.
  - US2: each symbol keeps its own indicator setup, shared by its intervals. All `AppState` indicator mutators take the symbol first; `setupFor()`, `hasOwnSetup()`, `openSymbol()` (copies the default on first open, never notifies); global getters removed. The assertion report lists 97 changed assertions: all call sites moved to the per-symbol API with the same expected values (compared one by one).
  - US3: "Reset this chart" (`resetSymbol()`: default setup, views of every interval forgotten; the open chart returns to the default view through `_manualResets`) and "Make default" (`makeDefault()`), each with a confirmation dialog, texts in both languages.
  - Documents: `specs/architecture.md` (component diagram, flows incl. the new reset / make-default sequence, class diagrams, Stored Data, Decision Log; also moved the misplaced 005 link back to its entry), `specs/README.md` row, `CLAUDE.md` (tree, AppState mutators, wiring, chart coordinates, Roadmap renumbered), `format-comparison.md` (actual scope, deviations, manual validation, Verdict: Spec Kit predicted the changed files exactly, legacy predicted a `ChartViewMemory` and `main.dart` / `app.dart` changes that did not happen), `legacy-design.md` Decision Log.
  - Process slips: two API errors interrupted Edits in US2 and left half-written test files (completed by the next Edit); in US3 the sheet's private methods were added one Edit before the buttons using them (two `unused_element` warnings for one step).

**Status**
- Branch `007-per-symbol-settings`, all work committed in one feature commit; not yet merged; `develop` at `0773b87`.
- `scripts/check.sh` passes: zero analyzer issues, all 464 tests pass (388 before the feature), language check and its tests pass, emulator and device script tests pass; assertion report: 97 changed assertions (reviewed, none weakened), none removed or skipped; lock file report: no change.
- T035 manual validation (quickstart steps 1–9 and "Update from an earlier version" on the web) passed, run by the owner on 2026-11-24. All 40 tasks are done.

**Next**
1. Merge `007-per-symbol-settings` into `develop` (and `main` if wanted).
2. Roadmap item 2 (renumbered): watchlist sorting, groups, change percentage, as `008` through `/speckit-specify` on `develop`.

## 2026-11-24 Watchlist change percentage, sorting and groups (feature 008)

**Done**
- `007-per-symbol-settings` was committed (`a009624`) and merged into `develop` (`ccd8ab2`) before this branch started.
- `008-watchlist-sort-groups` (this branch), roadmap item 2, full Spec Kit flow with both design formats: specify (owner answers: change since 00:00 UTC, sorting as a lasting mode, groups as separate lists) → plan → dual design documents → design confirmation (owner added: retry a failed day-open fetch 3 times before showing "—") → tasks → analyze (3 rounds: 1 HIGH, 4 MEDIUM, 7 LOW, all fixed) → implement, 44 tasks in 6 phases.
  - US1 (MVP): change since 00:00 UTC per row. `MarketRepository.fetchDayOpens()` (Binance `ticker/tradingDay`, `type=MINI`, chunks of 100, a rejected chunk asked again symbol by symbol, `parseDayOpens()`); `PriceFeed` fetches day opens after every price fetch, retries after 2 / 4 / 8 s keeping the previous opens, drops opens of an earlier day after the third failed retry, refetches at 00:00:01 UTC (injectable `now`); pure `DayOpen` / `dayChangePercent()`, `formatPercent()` / `percentSign()` (colour by the rounded value).
  - US2: manual order (`ReorderableListView`, drag handle, row menu move up / down) and a lasting sort per list (`ListSort`, pure `sortSymbols()`: stable, names ignoring case, missing values last); a sorted list keeps its order while a finger is down or it scrolls and re-sorts once on release; new key `listSorts`.
  - US3: groups (`WatchGroup`, ids `g<n>`, `validateGroupName()`: trimmed, 40 characters, unique ignoring case, "All" reserved in both languages) as separate lists switched by chips; row menu → groups dialog with checkboxes; add while a group is shown adds to both; remove on "All" removes everywhere, in a group only there; rename / delete (confirmed) from the app bar menu; new keys `groups`, `shownList`.
  - Found by existing tests and fixed: the row subtitle overflowed a 360 px screen (now `Wrap`); the pull-to-refresh test flung a `ListView`, which the manual order no longer is (fling target changed to `RefreshIndicator`, no expectation changed, so the assertion report lists nothing). Found by new tests: the name dialog disposed its controller during the closing animation (now `_GroupNameDialog` owns it).
  - Documents: `specs/architecture.md` (component diagram, startup flow with day opens, new flows "Sorting and holding the order" and "Groups", class diagrams, Stored Data, Decision Log), `specs/README.md` row, `CLAUDE.md` (tree, AppState mutators, Market Data, Roadmap renumbered), `format-comparison.md` (actual scope, effort, manual validation, Verdict: Spec Kit predicted the changed files; legacy predicted a `WatchlistState` and `main.dart` / `app.dart` changes that did not happen), `legacy-design.md` Decision Log, contract (`groups-done`).
  - Process slips: about ten edits used an import, type or private helper before adding it, or added it one edit before its use (US1–US3); each was fixed by the next edit and the analyzer hook caught all of them. Cause: one change split into too many small Edits; keep import and first use (or definition and use) in one Edit, or Write the whole file.

**Status**
- Branch `008-watchlist-sort-groups`, nothing committed yet; `develop` at `ccd8ab2`.
- `scripts/check.sh` passes: zero analyzer issues, all 569 tests pass (464 before the feature), language check and its tests pass, emulator and device script tests pass; assertion report: none changed, removed or skipped since `develop`; lock file report: no change.
- Manual validation: the owner validated US1, US2 and US3 on the web after each phase (2026-11-24). "Update from an earlier version" is covered by automated tests only. All 44 tasks are done.

**Next**
1. Commit `008-watchlist-sort-groups` and merge it into `develop` (and `main` if wanted).
2. Roadmap item 2 (renumbered): drawing tools (trend lines, horizontal lines), price alerts; or item 1, more indicators.

## 2026-11-25 Chart drawings and price alerts (feature 009)

**Done**
- `008-watchlist-sort-groups` was committed (`82b24e7`) and merged into `develop` and `main` (`c01d66b`) before this branch; the 009 design documents were committed as `94cf84f` (three `/speckit-analyze` rounds, all findings fixed).
- `009-chart-drawings-alerts` (this branch), roadmap item 2, implemented in 6 phases (48 tasks).
  - Setup (T001–T003): `flutter_local_notifications` 23.0.4. It turned out to support the web (own service worker), so the owner chose it for the web too; `web` stays transitive and no own browser code was written (research D8, plan, contract, data model and tasks revised). Android: `POST_NOTIFICATIONS`, `compileSdk = 37` (plugin minimum, Gradle installed the platform), core library desugaring, `multiDexEnabled`.
  - Foundational (T004–T016): `Drawing` (`HorizontalLine`, `TrendLine`, `ChartPoint`, ids `d<n>`) and `Alert` JSON; pure `ChartFrame` (price ↔ y, moment ↔ x with extrapolation) and `hitDrawing()`; `snapPrice()`; `drawings.<SYMBOL>` in `SettingsStore`; drawing members of `AppState`; the painter uses `ChartFrame` (no visible change).
  - US1 (MVP): tool row (`tool-hline`, `tool-trend`, `drawing-delete`), a horizontal line in two taps at the snapped price, select by tap, move by dragging the selected line (decided at pointer down), delete; gestures unchanged without a tool; `CandleChartPainter.frame()` gives the gestures the painted geometry.
  - US2: trend lines in three taps with a preview, end and body dragging, anchored to moments (also in the empty area); SC-002 paint test (50 drawings ≤ 2 ms more per paint).
  - US3: `alertLevel()` / `evaluateAlert()`; alert members of `AppState`; `AlertMonitor` (owned by a now stateful `FinChartApp`, one subscription for symbols with waiting alerts, not paused while hidden, SnackBar in front, notification while hidden, queue without permission); `PluginAlertNotifier` with `_io` / `_web` selectors; alert sheet on the chart, alert style (dashed amber, axis mark); `/alerts` page (`AlertsRoute`, bell buttons on both pages, notifications banner); 21 new texts in both languages.
  - Documents: `specs/architecture.md` (component diagram, startup and painting flows, new flows "Placing and moving a drawing" and "An alert fires", class diagrams, Stored Data, Decision Log incl. the exception to 005's pausing), `specs/README.md` row, `CLAUDE.md` (tree, drawings and alerts conventions, Android settings, Roadmap), `format-comparison.md` (actual scope, deviations, Verdict: Spec Kit predicted the changed files; neither format foresaw the plugin's web support), `legacy-design.md` Decision Log; contract additions (`UnsupportedAlertNotifier`, `show(..., channelName)`, `requestPermission()`, `alert-snackbar-open`).
  - Process: about a dozen Dart edits used an import, type or member before adding it, also after the owner approved on 2026-11-25 the rule "one Edit per Dart file per message, import or definition first" (saved as a memory); each was fixed by the next edit. Two new tests had their own expectations corrected (trend prices to 1e-9; wait for the SnackBar before tapping its action); no existing assertion changed.

**Status**
- Branch `009-chart-drawings-alerts`, all work committed in one feature commit and merged into `develop`; `main` at `c01d66b`.
- `scripts/check.sh` passes: zero analyzer issues, all 674 tests pass (569 before the feature), language check and its tests pass, emulator and device script tests pass; assertion report: none changed, removed or skipped; lock file report: 9 packages added (the plugin and its dependencies).
- `flutter build apk --debug` and `flutter build web` succeed (the web build contains the plugin's `notifications_service_worker.js`).
- T042 manual validation (quickstart steps 1–12 on the web and on Android, steps 8–9 cover the plugin) run by the owner and reported done on 2026-11-25. All 48 tasks are done.

**Next**
1. (done) Manual validation.
2. Commit `009-chart-drawings-alerts` and merge it into `develop` (and `main` if wanted).
3. Then a small feature (e.g. `010-dart-edit-order-guard`): a PreToolUse guard that refuses a second Edit of the same Dart file in one message, `unused_*` warnings non-blocking and errors blocking in the analyzer hook, and the CLAUDE.md Development Workflow rule rewritten accordingly. Also in 010 (owner, 2026-11-25): `"remote.restoreForwardedPorts": false` in `dev_config/vscode/settings.json`, because Dart-Code forwards the random VM service / DDS / DTD / DevTools ports of every debug session through `vscode.env.asExternalUri()` ("User Forwarded"), VS Code never removes them when the session ends, and restores them all on every window reload; a pre-launch task cannot remove them (no CLI or API from WSL), so the list is cleared by a window reload instead.

## 2026-11-25 Dart edit order guard and forwarded ports (feature 010)

**Done**
- `009-chart-drawings-alerts` was committed (`59db56c`) and merged into `develop` (`65c7c8b`) before this branch, after the owner's manual validation.
- `010-dart-edit-order-guard` (this branch): full Spec Kit flow with both design formats: specify → plan (research D1–D8 from this session's transcript: the calls of one assistant message are separate `tool_use` lines sharing `message.id`) → dual design documents → design confirmation (owner) → tasks → analyze (round 1: 1 HIGH, 3 MEDIUM, 3 LOW, all fixed; round 2: none) → implement, 27 tasks in 7 phases.
  - US1 (MVP): `PreToolUse` hook `Edit|Write` (`dev_config/claude/hooks/pre_edit_guard.sh` → `tool/edit_guard.dart --hook pre-edit`) refuses a change of a `.dart` file when an earlier Edit / Write of the same message changes the same file; the current call is found by `tool_use_id` or by name and input; stateless; unreadable input, missing calls and sidechain calls pass. 0.23 s on a 6.9 MB transcript.
  - US2: `post_edit_analyze.sh` asks `tool/edit_guard.dart --analyzer-verdict` only when the analyzer reported issues; only `unused_import`, `unused_element`, `unused_field`, `unused_local_variable`, `unused_element_parameter` → exit 0 with `additionalContext`; anything else blocks as before. `scripts/check.sh` unchanged.
  - US3: `CLAUDE.md` Development Workflow item 6 rewritten (one Edit / Write per Dart file per message, import or definition first, the five warnings as information, reasons 003 / 008 / 009), hooks paragraph, Common Commands, tree.
  - US4: `"remote.restoreForwardedPorts": false` in `dev_config/vscode/settings.json` (installed).
  - Documents: `specs/architecture.md` (development checks subgraph, Decision Log), `specs/README.md` row, `format-comparison.md` (scope, measurements, Verdict), `legacy-design.md` Decision Log.

**Status**
- Branch `010-dart-edit-order-guard`: design documents (`45c1efa`), implementation (`fad19f9`) and the validation results committed, merged into `develop`.
- `scripts/check.sh` passes: zero analyzer issues, all 697 tests pass (674 before the feature), language check and its tests pass, emulator and device script tests pass; assertion report: none changed, removed or skipped; lock file report: no change.
- Hooks installed with `scripts/install_dev_config.sh -y`. The post-edit change is live already (the script runs anew each time); the new `PreToolUse` registration loads only in a new Claude Code session.
- T022 manual validation (quickstart steps 1–5) done by the owner on 2026-11-25; in the resumed session the refusal was also observed live, the hook input carries `tool_use_id`, and identical duplicate Edits are rejected by Claude Code before the hook. All 27 tasks are done.

**Next**
1. (done) Manual validation.
2. Commit `010-dart-edit-order-guard` and merge it into `develop` (and `main` if wanted).
3. SC-001: the handoff note of the next feature states whether any analyzer error right after an edit came from the order of edits in one message.
4. Roadmap item 1 or 2 (more indicators, more drawing tools / alert conditions).

## 2026-11-26 Fibonacci retracements and text notes (feature 011)

**Done**
- `010-dart-edit-order-guard` was merged into `develop` and `main` (`58d31d8`, `e75dc18`) before this branch.
- `011-fibonacci-text-drawings` (this branch): full Spec Kit flow with both design formats: specify → plan (research
  D1–D10) → dual design documents → design confirmation (owner, 2026-11-26: Fibonacci keys `first` / `second`, the
  `characters` dependency) → tasks → analyze (round 1: 4 MEDIUM, 5 LOW, all fixed; round 2: none) → implement, 41 tasks
  in 5 phases.
  - Phase 1: `characters` made a direct dependency (same locked version); the pending `.gitignore` lines for
    `.widget_preview/` kept for this commit.
  - Phase 2: sealed `LineDrawing` between `Drawing` and the two line kinds owns the alert; `alertLevel()`,
    `AppState.alertDrawings`, `setAlert()` / `deleteAlert()` / `updateAlert()`, the alert monitor and the alert list
    take lines only. No behaviour change; all 697 existing tests passed unchanged.
  - US1 (MVP): `FibRetracement` (points in the order set, eleven levels, non-positive left out), `formatRatio()`,
    Fibonacci hit tests (points, levels within the time span, joining line), two-tap placement shared with trend lines
    (`_pendingStart`, preview of all levels, a second tap at the first moment keeps waiting), painting with labels kept in
    the plot area, `tool-fib`, no alert button for it.
  - US2: `TextNote` (anchor and at most 100 user-perceived characters), `ChartFrame.noteSize` / `noteRect()` shared by
    painting and hit tests, `DrawingTool.text` and `CandleChart.onPlaceNote`, note boxes (wrapped at 180 px, anchor dot,
    handle when selected), `tool-text`, `drawing-edit`, `_NoteDialog` (`note-field` with counter, `note-save` only for a
    non-empty trimmed text, `note-cancel`); five new `AppStrings` members in both languages.
  - SC-002: a bounded label layout cache in the painter is required: 50 Fibonacci retracements cost +4.5 ms per paint
    without it (over 2 ms) and +0.6 ms with it; 50 mixed drawings +0.4 ms.
  - Documents: `specs/architecture.md` (component diagram, painting and placing flows, class diagrams, Stored Data,
    Decision Log), `specs/README.md` row, `CLAUDE.md` (tree, "Drawings and alerts" convention, Roadmap),
    `format-comparison.md` (actual scope, measurements, manual validation, Verdict: Spec Kit predicted every changed
    file and nothing else; legacy missed the label cache, `formatRatio()` and the dependency), `legacy-design.md`
    Decision Log.
  - SC-001 of 010: in this feature no analyzer error right after an edit came from two edits of one file in one message.
    All were expected and fixed by the next edit: tests written before their class, `switch` statements over the sealed
    `Drawing` lacking the new case once the class existed, and `_onTap()` after the new enum value. The guard was never
    triggered. Two new flow tests failed on their first run (a missing `pump()` before tapping save, an exact price
    compare after a drag) and were fixed in the new tests themselves.

**Status**
- Branch `011-fibonacci-text-drawings`: design documents committed (`5f8de9f`); implementation and documents ready to
  commit, not merged yet.
- `scripts/check.sh` passes: zero analyzer issues, all 751 tests pass (697 before the feature), language check and its
  tests pass, emulator and device script tests pass; assertion report: none changed, removed or skipped; lock file
  report: no package version changed (`characters` turned direct).
- Manual validation (quickstart steps 1–10, web and Android) done by the owner on 2026-11-26. All 41 tasks are done.

**Next**
1. Commit `011-fibonacci-text-drawings` and merge it into `develop` (and `main` if wanted).
2. Roadmap item 1 or 2 (more indicators; rays, channels, alert conditions beyond lines).

## 2026-11-26 MVRV Z-Score sub-pane: design and Phase 2 (feature 012, in progress)

**Done**
- `011-fibonacci-text-drawings` committed (`4c20028`) and merged into `develop` (`04596e3`) and `main` (`278f36b`);
  `develop` follows `main`.
- `012-mvrv-zscore` (this branch, nothing committed yet): specify (owner: sub-pane, every asset the source has, every
  interval; zones 0 for all and 7 for BTC only; no alerts) → plan (research D1–D10; data from the Coin Metrics Community
  API without a key, measured: whole BTC history in one 0.8 MB request, CORS open; FR-007 refined to an hourly refetch
  while yesterday is missing) → tasks (48) → dual design documents → `/speckit-analyze` (round 1: 2 HIGH, 4 MEDIUM, 6 LOW,
  all fixed) → design confirmed by the owner.
  - Phase 2 (foundation): `MvrvDay` / `baseAssetOf()`, `mvrvZScore()` (Welford), `OnChainRepository` /
    `CoinMetricsRepository` (catalog and history, follows `next_page_url` only on its own service, at most 10 pages),
    `MvrvConfig` in `IndicatorSetup`, `ChartPane.mvrv` (appended), `paneMvrv`, `MvrvFeed` (catalog once per run, series
    per asset, hourly refetch while yesterday is missing, retry), `AppState.setMvrv()`; `ChartScreen._subPane()` returns
    null for `mvrv` until US1 (T029).
  - Existing tests updated with the owner's approval for the new pane: 9 full pane lists got `ChartPane.mvrv` appended;
    the 2 "past either end" tests now use `ChartPane.defaultOrder.first` / `.last` (the assertion report lists these 4
    lines).
  - SC-001 of 010: every analyzer error right after an edit was expected (tests written before their code, switches over
    `ChartPane` lacking the new value); none came from two edits of one file in one message.
- Two responses in this session were stopped by a safety classifier (Anthropic's, not the project): one owner message,
  and the response writing T011, whose edit therefore never ran.

**Status**
- Branch `012-mvrv-zscore`: design documents and Phases 1, 2 and 2b committed together.
- Phase 2b (new session): T011 added the group "MVRV Z-Score settings" to `test/state/app_state_test.dart` (default off,
  writes only `setup.<SYMBOL>`, unchanged value neither notifies nor writes, reset and make default carry it); T011a
  `scripts/check.sh` passes: zero analyzer issues, 793 tests pass, language check and script tests pass; assertion
  report: the 4 approved boundary changes; lock file: no change (no new package).

**Next**
1. Phase 3 (US1, MVP): `mvrvForCandles()` / `mvrvAxisRange()`, `MvrvPane` and painter branches, `FinChartApp.onChain` +
   `MvrvFeed` wiring, `ChartScreen` and the sheet switch; then stop for the owner's validation with real data.
2. Phases 4–6 (US2 intervals, US3 other assets, documents), then commit and merge.

## 2026-11-27 MVRV Z-Score sub-pane: Phases 3–6 (feature 012)

**Done**
- Phase 3 (US1, MVP), committed `ff3ad23`: `mvrvForCandles()` / `mvrvAxisRange()`, `MvrvPane` (zones, zero line,
  legend, `mvrv-retry`), `FinChartApp.onChain` with the app-owned `MvrvFeed`, `CoinMetricsRepository()` in `main.dart`,
  `mvrv-switch` in the indicator sheet.
- Owner report (15m and 1w showed nothing after switching from 1d / 4h): 1w was Phase 4 work; on 15m the whole visible
  range (120 candles = 30 hours) lay after the latest published day (Coin Metrics was at 2026-11-25 on 2026-11-27).
  Owner chose to show the latest value in the legend: new FR-011 and an edge case in `spec.md`, contract and data model
  updated, tasks T033a / T035a; `mvrvLatest()`, `formatUtcDate()`, `AppStrings.mvrvLatest()`, `MvrvPane.latest`. The
  latest value is shown after the dash rather than instead of it, so no existing assertion changed.
- Phase 4 (US2), committed `aa6cb25`: weekly candles take the latest published day of their seven UTC days;
  `ensure()` again on an interval switch and `onShow`.
- Phase 5 (US3), committed `5184a93`: `mvrvUnsupported`; the sheet loads the catalog when it opens and disables the
  switch for an asset outside it; `ChartScreen` now loads the catalog before the values (research D3; T029 had only
  called `ensure()`, so a copied default on an unsupported asset made a request); the reason in the sub-pane legend.
- Phase 6: `specs/architecture.md` (principles, component diagram, opening and painting flows, class diagrams, Stored
  Data, Decision Log), `specs/README.md` row, `format-comparison.md` (actual scope, SC-004 240 → 241 µs, Verdict),
  `legacy-design.md` Decision Log, `CLAUDE.md` (tree, principle, sub-pane wiring, Market Data, Roadmap).
- SC-001 of 010: three analyzer errors came from a use sent before its definition in a later message (`_afterDay`,
  the `MvrvFeed` import, the local `mvrvUnsupported`), each fixed by the next edit; none from two edits of one file in
  one message. One new flow test failed first on an invalid lifecycle transition and was fixed in the test. Several
  between-step messages were written in English and restated in Chinese after the hooks reported them.

**Status**
- Branch `012-mvrv-zscore`: all 50 tasks done and committed; merged into `develop` and `main` (owner's request).
- `scripts/check.sh` passes: zero analyzer issues, 829 tests pass (793 before Phase 3), language check and script tests
  pass; assertion report: the 4 boundary changes approved in Phase 2; lock file: no change.
- Manual validation (T046, quickstart.md steps 1–8) done by the owner on 2026-11-27; T048 passed on the final state.

**Next**
1. Roadmap item 1 or 2 (more indicators; rays, channels, alert conditions beyond lines).

## 2026-11-27 Constitution 2.0.0, integration tests (014, paused), web day-opens bug (015, spec only)

**Done**
- 012 `mvrv-zscore` finished: FR-011 (latest published day in the legend; owner report on 15m), Phase 4 (weekly),
  Phase 5 (other assets; the chart now loads the catalog before the values), Phase 6 documents; merged into `develop`
  (`0d46069`) and `main` (`2bc4a65`) after the owner's manual validation.
- 013 `drawing-color-size`: spec only (colour and size for all four drawing kinds, remembered per kind, waiting alerts
  dashed in the drawing's own colour), committed on its branch (`6e7fa7d`); paused before `/speckit-plan`.
- Constitution 2.0.0 (owner's rule "every test automated", committed on `develop`, `a0c6317`): Principle II requires an
  automated test for every requirement; unreachable code in thin wrappers covered by integration tests; manual checks
  only supplement; a transition clause until the integration script exists.
- 014 `integration-tests` (branch, last commit `29a0725`, WIP): spec, plan (D1–D14), tasks (45 + T029a), dual design
  documents, `/speckit-analyze` round 1 fixed. Implemented Phases 1–5 and part of 6: `scripts/integration_test.sh`
  (device run, owner-data guard, lock, time budget; 40 fake-tool cases), merge hook step in `pre-commit` (17
  throwaway-repository cases), `integration_test/` groups with negative controls, `emulator.sh` uses `-gpu host` under
  WSL (owner approved the test change). On the emulator 17 of 17 device tests pass (64–85 s).
- Incidents and findings of 014 (all recorded in its research.md):
  - The first spike deleted the owner's app data on the emulator (`flutter test` uninstalls by default); restored
    from a backup; the script now always passes `--no-uninstall` and guards the owner's `flutter.` entries (exit 7).
  - `swiftshader_indirect` crashed the API 36 emulator while drawing charts → `-gpu host`.
  - In the browser only widget tests are reported, so a failing `test()` passed silently → every case is a
    `testWidgets` (`integrationTest()`), the web summary travels as report data through the driver.
  - `flutter drive` hard-codes `--disable-notifications` → `--chrome-binary` wrapper (to be added as
    `scripts/integration_chrome.sh`, T032); with it web notifications pass (policy works headless).
  - Real app bug on the web: day opens missing when the watchlist has an unknown symbol (400 without CORS headers).
- 015 `fix-web-day-opens` (this branch): bug-fix spec with reproduction and acceptance criteria; checklist passes.
- A message drifted into Japanese; the reply-language hooks let it through (any Han ideograph passes). Recorded in
  memory; owner's decision: fix as its own bug-fix spec after 014.

**Status**
- Branch `015-fix-web-day-opens`: spec and this note committed; next step `/speckit-plan`.
- Branch `014-integration-tests`: WIP committed (`29a0725`); `scripts/check.sh` passed at that commit (835 tests,
  added checks 9 s of 20 s). The merge hook on that branch runs integration tests on merges into `develop` / `main`.
- Branch `013-drawing-color-size`: spec only.
- `develop` = `main` + constitution 2.0.0 (`a0c6317`).
- Emulator: the owner's app and data are as before 014 (byte-identical to the backup in `.dev/emulator-backup/`);
  Chrome 158 and chromedriver 158 installed, localhost notification policy in place.

**Next**
1. 015: `/speckit-plan` (how to tell a rejected symbol from a lost connection in the browser; fake client that turns a
   400 into a network failure), dual design documents, owner's confirmation, tasks, analyze, implement, merge into
   `develop`.
2. 014: rebase or merge `develop` in, finish T029a, T028, T032–T034 (web part of the script with
   `scripts/integration_chrome.sh`), Phase 7 documents (constitution clause closed by `/speckit-constitution`,
   templates, `CLAUDE.md`, architecture), handoff note on that branch, merge (its own hook runs the integration tests).
3. Bug-fix spec for the reply-language hooks (kana counts as not Chinese).
4. 013: resume at `/speckit-plan`.

## 2026-11-28 Day opens on the web with an unknown symbol (015, bug fix)

**Done**
- 015 `fix-web-day-opens`: plan (research D1–D5, `contracts/day-opens.md`), dual design documents, tasks (18),
  `/speckit-analyze` round 1 (4 MEDIUM, 2 LOW, all fixed), implementation of all tasks.
- Measured on 2026-11-28: `/api/v3/ping` and successful `ticker/tradingDay` answers carry
  `access-control-allow-origin: *`, the 400 for an unknown symbol does not.
- `BinanceRepository(opaqueRejections:)` (default `kIsWeb`): with it, a chunk's network error before anything
  succeeded is followed by `GET /api/v3/ping`; a failing ping rethrows the network error (outage), a successful one
  falls back to symbol by symbol and leaves out every symbol that still fails. Android unchanged; with known symbols
  only no request is added.
- 9 new tests in `test/data/binance_repository_test.dart` with a browser-like `MockClient` (non-200 →
  `ClientException('Failed to fetch')`); before the fix 5 failed and 4 passed (the two guards named in T009, the
  known-symbols-only chunk test and the default test), as `/speckit-analyze` F1 predicted. Existing tests unchanged.
- Documents: `specs/architecture.md` (sequence note, Decision Log), `CLAUDE.md` (Architecture line, Market Data),
  `specs/README.md`, format comparison verdict (keep both; documents were not independent).
- Owner's standing rule recorded in memory: plain file work and `.md` design documents need no confirmation; ask only
  for system-root changes, keys / secrets, external connections and other security concerns.

**Status**
- Branch `015-fix-web-day-opens`: all 18 tasks done and committed (plan `fd78ba1`, tasks `cbe6ae9`, implementation
  and documents in the last commit of the branch); merged into `develop` on the owner's request (2026-11-28).
- `scripts/check.sh` passes: zero analyzer issues, 838 tests pass, language check and script tests pass; assertion
  report: none changed, removed or skipped; lock file: no change.
- SC-004 (014's web integration test in Chrome) not run here: it exists only on `014-integration-tests`.

**Next**
1. Commit 015 and merge it into `develop` (owner's request), before 014.
2. After that merge: merge `develop` into `014-integration-tests`, rerun its web integration test "day opens skip an
   unknown symbol and start at 00:00 UTC" in Chrome and record SC-004 in 014's tasks / notes; then continue 014
   (T029a, T028, T032–T034, Phase 7, merge).
3. Bug-fix spec for the reply-language hooks (kana counts as not Chinese).
4. 013: resume at `/speckit-plan`.

## 2026-11-28 Integration tests finished (014)

**Done**
- 014 `integration-tests`, whole branch: spec, plan (D1–D14), tasks, dual design documents, `/speckit-analyze` round 1;
  `scripts/integration_test.sh` with the device run on the Android emulator (`flutter test --no-uninstall`, owner-data
  guard, permission grant, lock, time budget) and, this session, the web run in headless Chrome (prerequisites Chrome /
  matching chromedriver / localhost notification policy, chromedriver on a free port always stopped, `flutter drive`
  through `scripts/integration_chrome.sh`, which drops `--disable-notifications`, summary from the driver's report
  data); `integration_test/` groups `notifier-device`, `notifier-web`, `market`, `onchain`, `app` with negative
  controls; the merge hook runs the script after `scripts/check.sh` on merges into `develop` and `main`;
  `scripts/test_integration_test.sh` (73 cases with fakes) and `scripts/test_git_hooks.sh`; the emulator uses
  `-gpu host` under WSL.
- `develop` (with the 015 fix) merged into this branch (`55dd20e`); the first attempt's pre-commit failed once for a
  reason that could not be recovered (the per-check logs were overwritten), two runs after it passed.
- T033: cold run 113 s of 900 s, warm run 77 s of 600 s, 17 device and 16 web tests passed each time, owner data
  unchanged. 015 SC-004 verified: "day opens skip an unknown symbol and start at 00:00 UTC" passes in Chrome.
- Found by T033 and fixed: the emulator started by a run inherited the lock's descriptor and blocked the next run
  (`flock -w 1200`); the emulator script, the permission poller and chromedriver now start with descriptor 9 closed
  (script test 33a). The stale emulator was stopped with `adb emu kill` to release the lock.
- Phase 7: manifest test against "verified / checked by hand" (the phrases were already gone, so it passed at once;
  kept as a guard), "supplement only" notes in the quickstarts of 009 / 011 / 012, `specs/architecture.md`
  (principle row, component diagram, Decision Log), `specs/README.md`, `CLAUDE.md` (commands, logs, tree, merge hook,
  notifier line), plan / tasks templates, format comparison verdict (Spec Kit predicted the scope better, legacy found
  the shared-resource gaps; suggestion: a "shared resources and side effects" row in the plan template).
- Constitution 2.1.0 (T035, owner approved the draft; MINOR): the transition clause becomes the permanent rule
  "integration tests before every merge into `develop` and `main`"; Principle II names the emulator and headless Chrome.
- Known difference, documented in the contract: web summary lines carry the test description without the group name.
- First merge into `develop` cancelled by `scripts/test_git_hooks.sh` (6 of 17 failed): inside the pre-commit of a real
  `git merge`, git's `GIT_REFLOG_ACTION=merge 014-integration-tests` leaked into the throwaway repositories (git keeps
  an inherited value), so their merges and commits looked like the outer merge. Fixed by `clean_git_env` at the top
  of the script (inherited `GIT_*` removed, identities kept) with regression case 18; this was also the unexplained
  first failure when merging `develop` into this branch. The merge was aborted and redone after the fix.
- Owner's standing rules this session: plain file work and `.md` design documents need no confirmation; ask for
  system-root changes, keys / secrets, external connections and other security concerns.

**Status**
- Branch `014-integration-tests`: every task done, T043 included (final `scripts/check.sh` and
  `scripts/integration_test.sh`); committed and merged into `develop` on the owner's request (2026-11-28).
- `scripts/check.sh` passes: zero analyzer issues, all tests, language check, all script tests (integration 73, git
  hooks), added checks 13 s of 20 s; assertion report: none changed, removed or skipped.
- `scripts/integration_test.sh` passes on both platforms (see T033). The emulator is running (started by the run).

**Next**
1. Merge `develop` into `main` when the owner asks (the merge hook runs the integration tests).
2. Bug-fix spec for the reply-language hooks (kana counts as not Chinese).
3. 013: resume at `/speckit-plan`.

## 2026-11-28 Reply-language hooks catch Japanese and mostly English text (016)

**Done**
- `develop` merged into `main` (`6f05645`; check and integration tests passed in the hook), `develop` = `main`.
- 016 `fix-reply-kana` (bug fix): spec (owner's clarification Q1 = B: also mostly English text), plan with a
  calibration on the 15 local transcripts (counts only), dual design documents, tasks, `/speckit-analyze` round 1
  (1 CRITICAL: SC-006 rested on a throwaway script → tested `--calibrate` mode; 2 MEDIUM, 2 LOW; all fixed),
  implementation of all 30 tasks.
- `replyVerdict()`: prose with a kana letter → `japanese` (first); prose with Han ideographs, Latin letters at the
  minimum, at least 5 per Han ideograph and at least 3 English function words → `mostlyEnglish`. All four guards and
  `--file` name the cause; English cases keep their 004 / 006 texts. `--calibrate <transcript>...` prints counts per
  kind and reason and the ids of send-backs with Han ideographs, never text.
- Findings: the recorded Japanese drifts were all visible thinking, not messages; the calibration found 2 earlier
  mostly English messages that had passed. During implementation the new post-tool rule caught 2 more Japanese
  thinking drifts live. Three existing 004 / 006 test inputs used two Han ideographs before an English sentence as
  "Chinese" and failed under US2; with the owner's approval their Chinese part was made realistic, assertions unchanged
  (the assertion report lists 2 changed lines).
- Twice, while writing the calibration code, the assistant's response was stopped by a safety classifier (category
  `reasoning_extraction`), shown as an API error; likely because the code and conversation processed thinking-block
  text. The final implementation reuses `readTranscript()` and never prints or copies thinking text.
- `T024`: `--calibrate` on the local transcripts after implementation: every send-back of a text with Han ideographs is
  a true drift (2 mostly English texts, 5 Japanese thinking blocks); 0 false send-backs (research.md).

**Status**
- Branch `016-fix-reply-kana`: all 30 tasks done and committed; merged into `develop` on the owner's request
  (2026-11-28; the merge hook runs the integration tests).
- `scripts/check.sh` passes: zero analyzer issues, all tests (`test/tool/reply_language_test.dart` 58 → 88), language
  check and script tests; assertion report: 2 changed lines (the owner-approved sample inputs); lock file: no change.

**Next**
1. Merge `develop` into `main` when the owner asks.
2. 013 `drawing-color-size`: resume at `/speckit-plan`.

## 2026-11-28 Drawing colour and size (013)

**Done**
- 013 `drawing-color-size`: plan, research D1–D11, data model, contract, quickstart; dual design documents
  (`legacy-design.md`, `format-comparison.md`; the legacy document caught two gaps, the preview style and the axis
  price label colour, folded in as D10 / D11); tasks (36); `/speckit-analyze` round 1 (2 HIGH, 3 MEDIUM, 2 LOW) and
  round 2 (2 LOW), all fixed (I1 with the owner's option (a): choosing a tool clears the selection); implementation of
  all 36 tasks in 7 phases.
- Every drawing has a `DrawingStyle` (9 offered colours, size step 0–3: line widths 1.2 / 2 / 3 / 4, note text sizes
  10 / 12 / 14 / 18; the defaults are the earlier look, `style` stored only when not default). The `drawing-style`
  button of a selected drawing opens `_StyleSheet`, whose choices apply at once.
- `AppState` remembers the last style per kind app-wide (`drawingStyles`); `addDrawing()` applies it, and the preview
  uses it (`CandleChart.newDrawingStyle`, `DrawingTool.kind`).
- The painter takes colour, width and dash from `strokeOf()`: a waiting alert dashes the line in its own colour (no
  amber line, a deliberate change from 009); the amber axis mark stays; the axis price box of a horizontal line is in
  its colour with `labelTextOn()` text.
- SC-004: 50 drawings in mixed styles add about 0.34 ms per paint (budget 2 ms).
- Documents: `specs/architecture.md` (diagrams, new flow "Styling a drawing", Stored Data, Decision Log),
  `specs/README.md`, `CLAUDE.md`, dual design documents (actual scope, Verdict, Decision Log).

**Status**
- Branch `013-drawing-color-size`: all 36 tasks done and committed; merged into `develop` on the owner's request
  (2026-11-28; the merge hook runs the integration tests).
- `scripts/check.sh` passes: zero analyzer issues, all tests (926), language check and script tests; assertion report:
  none changed, removed or skipped; lock file: no change.

**Next**
1. Merge `develop` into `main` when the owner asks.
2. Roadmap: more drawing tools (rays, channels) or alert conditions beyond lines.

## 2026-11-29 Coin and source icons (017)

**Done**
- 017 `market-sources-icons` (first part of the request for more sources; Bybit, Hyperliquid and Coinbase follow in 018,
  their clarified requirements kept in the spec): the legacy design's three gaps folded in (research D11–D14: an icon
  is stored only when it renders, a failing storage write keeps it for the run, screen readers read each part once;
  the alerts screen unchanged); tasks (36); `/speckit-analyze` round 1 (1 HIGH, 4 MEDIUM, 7 LOW) and round 2 (1 LOW),
  all fixed; implementation of all 36 tasks in 6 phases.
- Coin icons: web3icons 4.0.61 (MIT, accepted by the owner with `flutter_svg`) from jsDelivr. T001 found that the npm
  package ships ES modules, not SVG files, so `svgFromModule()` takes the SVG out (nothing else accepted); the
  "background" variant replaced "branded" to match the owner's example (white B on an orange circle). One app-wide
  `CoinIconFeed` (store first, one download per coin, 4 at once, a miss asked again after 24 h, `renders()` check, full
  storage tolerated); `CoinAvatar` (icon or letter badge at a fixed size, source mark in lists and search, outside
  semantics) in the watchlist, search and chart title; the chart title reads "Binance · Spot" (kind translated) and is
  one semantics node (`chartTitleSemantics()`).
- SC-001 timing: the relative 10 % for building and scrolling failed beside the other test files (after three rounds:
  avatars rebuild only for their own coin, the compiled SVG cache raised to 256, steadier measurement); the cost is
  `flutter_svg` drawing, the feed adds nothing measurable. With the owner's approval the budget is now 1 ms per row
  built or scrolled (measured about 0.3–0.6 ms), live updates within 10 % (0.96–1.03).
- New integration group `icons` (device and web): BTC downloads and renders, an unknown ticker has no icon, negative
  control; the web run proves the cross-origin access.
- Documents: `specs/architecture.md` (components, flow "Showing a coin icon", classes, Stored Data, Decision Log),
  `specs/README.md`, `CLAUDE.md`, the 014 wrapper table, dual design documents (actual scope, Verdict, Decision Log).

**Status**
- Branch `017-market-sources-icons`: all 36 tasks done and committed (US1 in `e4ec6f1`, US2 / US3 and the documents
  after it); merged into `develop` on the owner's request (2026-11-29; the merge hook runs the integration tests).
- `scripts/check.sh` passes: zero analyzer issues, all tests (1010), language check and script tests; assertion report:
  3 changed lines in `test/tool/integration_manifest_test.dart` (five groups → six, six wrappers → seven, for the new
  group `icons`); lock file: `flutter_svg` and five dependencies added, `xml` 7.1.0 → 7.0.1 (committed with US1).
- `scripts/integration_test.sh` passed after US1 (both platforms, 157 s, owner data unchanged); it runs again in the
  merge hook.
- VS Code may still show "flutter_svg not found" until "Dart: Restart Analysis Server" (pubspec changed through Bash).

**Next**
1. Merge `develop` into `main` when the owner asks.
2. 018: market sources (Bybit, Hyperliquid, Coinbase) through `MarketSource` / `listingOf()` and a symbol identity with
   source and market.

## 2026-11-30 More market sources (018)

**Done**
- 018 `more-market-sources` (the second part of the request for more sources, after 017): Bybit spot and linear
  perpetuals, Hyperliquid spot and perpetuals and Coinbase spot next to Binance spot; spec, plan, research (D1–D15,
  measured on the live services), data model, contract, quickstart, dual design documents and tasks (67); all tasks
  implemented in 8 phases, committed per phase (`15c9301` foundation and US1, `b1c372c` US2, `c1a1b4c` US3,
  `efeff84` US4, `a3bad0c` SC-004 timing, then the documents).
- Identity: every entry is a listing key (`Listing`: the bare symbol for Binance spot, `<market id>:<symbol>` for the
  others) in every place that held a symbol; nothing migrated, a store written by 017 loads unchanged as Binance spot
  (tested), and old links `/chart/<SYMBOL>` still open Binance spot.
- `MarketHub` of six markets; `PriceFeed` and `AlertMonitor` per market (one fetch, stream and day-open loop each, own
  status and errors, `statusOf()` / `errorOf()`), keys translated to source symbols and back; `CandleFeed` unchanged.
  `LiveConnection` gained `subscribe` and `keepAlive`. Day opens: only rows without one are asked, answers merged,
  missing rows retried like failures.
- Screens: search across every market's catalog with source / kind chips, case-insensitive on both sides (`kPEPE`),
  a failure notice and retry per market; rows with the perpetual mark and `row-offline-<KEY>`; the chart's source line
  per listing; every alert message and the alert list name the listing (`listingTitle()`, Binance included: the two
  009 expectations of the bare symbol became `titleOf('BTCUSDT')`, recorded in the legacy-design Decision Log).
- `scripts/test.sh` without arguments runs the timing tests (`*_perf_test.dart`) after the other tests, alone with
  `--concurrency=1` (T003, owner choice: the 017 icons timing test failed under the load of parallel isolates); a new
  timing test needs that suffix to get the quiet run (`candle_chart_paint_test.dart` is one without it).
- Coinbase REST moved from the Advanced Trade API to the Exchange API during T041 (owner decision): the Advanced Trade
  REST API answers browsers of a few origins only, found by the headless Chrome integration run. 4 h and weekly
  candles are built from hours and days; live candles are folded from trades on a REST seed.
- `MarketDataException.telling()`: in a batch of day-open requests an outage wins over a rejection, so an unknown
  symbol never hides why a market failed.
- New integration groups `bybit`, `hyperliquid`, `coinbase` (device and web); SC-001 catalogs and prices within 5 s
  (measured 0.4–0.7 s on the emulator).
- SC-004 timing (`test/widget/mixed_sources_perf_test.dart`): 200 entries over six markets vs 200 Binance entries:
  about −120 to 290 µs per built row, 75 µs per scrolled row (budget 1 000 µs), live updates 1.06 times as long
  (budget 1.10); `searchListings()` over 6 000 symbols at most 1.4 ms per keystroke.
- T065, the quickstart "By hand" supplement on the web build (2026-11-30, by the owner): all five steps as described
  (KAS search with both Bybit markets, three BTC entries with their own prices and drawings, the Hyperliquid perpetual
  chart on five intervals with Delta "—", the old `/#/chart/ETHUSDT?interval=4h` link, Bybit blocked in DevTools
  marking only Bybit rows and the search naming Bybit with a retry).
- Follow-up after the handoff (owner request, Phase 9, T068–T070): the watchlist shows one price error banner per
  failing market (`prices-error-<market id>`), naming its source and kind (`AppStrings.marketName()`) with its own
  error; its retry reloads only that market (`PriceFeed.refreshMarket()`). `pricesError()` takes the market name, so
  the language-switch flow and the strings test expect `Binance · Spot` in the text (assertion changes).
- Documents: `specs/architecture.md` (principles, component diagram, flows incl. the new "Symbol search" and "Coinbase
  live candle", class diagrams, Stored Data, Decision Log), `specs/README.md`, `CLAUDE.md` (architecture lines, Market
  Data, the restated market principle, integration groups, Roadmap), `format-comparison.md` (actual scope, Verdict),
  the legacy-design Decision Log.

**Status**
- Branch `018-more-market-sources`: all 70 tasks done; the phases are committed, the documents are committed with this
  note.
- `scripts/check.sh` passes: zero analyzer issues, all tests, language check and script tests; the assertion report
  lists the changed assertions since `develop` (the two 009 alert-title expectations, the 017 `listingOf()` test turned
  into the `Listing.parse` test, the integration manifest counts for the three new groups, and `price_feed_test`:
  an empty set now fetches nothing (no market in use), prices hold the watched listings only (the key translation),
  and the day-open fetch counts follow the per-market merge of only the missing rows; all made in US1 / US2 / US3 and
  committed); lock file: no change.
- `scripts/integration_test.sh` passed after the Coinbase move (both platforms, 91 cases, 142 s, owner data
  unchanged); it runs again in the merge hook.
- The watchlist timing tests (017 icons, 018 mixed sources) each failed once inside a full run (1 059 and 1 487 µs
  against 1 000 µs per built row) because building was measured over the 7 rows of the default test view; with the
  owner's approval both now use a tall view that builds 32 rows (at least 25 checked), budgets unchanged (legacy-design
  Decision Log). This changes `watchlist_icons_perf_test.dart` from 017 (the view and one added assertion).

**Next**
1. Merge `018-more-market-sources` into `develop` when the owner asks (the merge hook runs the integration tests).
2. Roadmap: more drawing tools (rays, channels) or alert conditions beyond lines; further markets are a repository plus
   a `Market` value and its source icon.

## 2026-11-30 README emulator fix (019)

**Done**
- Repository housekeeping before this branch (owner requests): 018 merged into `develop` (`30fd762`) and `develop`
  into `main` (`9be6389`, checks and integration tests passed, `develop` fast-forwarded to `main`); local branches
  003–018 deleted; a private GitHub repository `fin_chart` added as `origin` (default branch `develop`), `gh` installed
  in `~/.local/bin` as the git credential helper.
- Bug fix `019-fix-readme-emulator` (spec, plan, research, contract, tasks, dual design documents): README said WSL
  cannot use the Windows Android emulator and named the removed launch configuration "fin_chart: Android". Scope
  widened by the owner to the whole README.
- README: section 3 "Running on Android" with "Emulator (inside WSL)" (`scripts/emulator.sh --dry-run` / `--wait` /
  `--list`, F5 on "fin_chart: Android emulator (debug)", the Windows emulator for viewing only because WSL's `adb`
  cannot reach it) and "Real phone" (`scripts/android_device.sh pair` / `connect` / `usb` / `--list`, the device launch
  configuration); section 2 table with full task labels, both Android configurations and the integration tests; the
  feature list of `develop` (six markets, live data, MVRV Z, drawings and alerts, groups, icons, languages); a note on
  working under `/mnt/e`; the layout with every script family, `integration_test/` and `tool/`; current limitations.
- `test/tool/readme_test.dart` (contract rules R1–R9): no "cannot use ... emulator" sentence, the emulator and phone
  steps named, every quoted launch configuration and task exists, every script path exists and every option is a
  token of its usage lines, the feature list names every market source and feature keyword, no "not implemented"
  live-data sentence, the layout names every script and folder. Each rule failed on the old README first.
- Design changes during implementation (legacy-design Decision Log): R6 matches usage tokens (the scripts' usage
  forms differ); the test's section reader splits at headings (Dart has no `\z`).
- Documents: `specs/README.md` index, `CLAUDE.md` test list, `format-comparison.md` (scope, Verdict).

**Status**
- Branch `019-fix-readme-emulator`: all 16 tasks done; specification, plan, tasks, implementation and documents are
  committed with this note.
- `scripts/check.sh` passes: zero analyzer issues, all tests (README test: 11), language check and script tests;
  assertion report: no changed, removed or skipped assertions; lock file: no change.
- No wrapper added, so `scripts/integration_test.sh` was not run on the branch; the merge hook runs it.

**Next**
1. Commit the implementation and merge `019-fix-readme-emulator` into `develop` when the owner asks.
2. Roadmap: more drawing tools (rays, channels) or alert conditions beyond lines; further markets.

## 2026-12-01 Local and GitHub check flows, public repository (020)

**Done**
- 019 merged into `develop` and `main` through the old local flow (PR #1 of the old repository marked merged by the
  push).
- Feature `020-github-ci-checks` (spec with 7 clarifications, plan, research D1-D14, contract of 43 rules, tasks 60,
  dual design documents; `/speckit-analyze` run four times, every finding fixed): constitution 2.2.0 (integration tests
  on every commit, per-item reports, pull requests with green required checks, verification of development tooling).
- One item list `scripts/check_items.sh` (16 items) drives: `scripts/check.sh` (every local item for every commit, the
  integration tests on the emulator and in headless Chrome included, `--only`, `--list`, results recorded by tree in
  `.dev/checks/`); `.github/workflows/checks.yml` (one `ci/<item>` job per item, pinned Flutter from
  `dev_config/flutter-version`, GitHub-owned actions pinned by SHA, no secrets) and `session-log.yml` (`ci/session-log`
  for pull requests into `develop`); the reports (`pre-push` -> `scripts/report_checks.sh`, one `local/<item>` status per
  item, 17 s after a push in practice); the protection (`scripts/github_protection.sh`, applied to `develop` and `main`;
  the `github-settings` item compares it on every commit).
- Verification without a person: `scripts/verify_pr_checks.sh` + `tool/verify_checks.dart` check every pushed head's
  required contexts, the time to `ci/*` (4-6 min) and `local/*` (15-18 s), and that GitHub blocks exactly when a
  required check is not green (V3 confirmed on PR #1 of the new repository).
- Removed with the owner's approval: the merge-only integration step and session-log check of the pre-commit hook, the
  merge hook tests that covered them, `sync_develop.sh` with post-merge / post-commit.
- The repository was published: history rewritten to the owner's GitHub noreply address in a mirror (git filter-repo,
  `refs/pull/*` dropped, the audit test's planted password literal replaced), audited (0 findings in 165 commits,
  1 260 blobs, also on what GitHub serves), pushed to a new public `fin_chart`; the old private one is
  `fin_chart-archive`; local `origin`, branches and `user.email` switched (`docs/history-rewrite.md` with the SHA map).
- Trial findings fixed on the way: the inherited `GIT_INDEX_FILE` (a `git commit -a` failed tests) and
  `FIN_CHART_RECORD_TREE` reaching the items; a job-wide CI variable putting dart back on a hook test's `PATH`;
  `pre-push` committed as `100644` (`core.fileMode false` on `/mnt/e`; case 33 checks every hook); a refused push
  confusing the verifier; GitHub's e-mail privacy setting refusing a push (noreply address).
- Owner decisions: timing tests required locally only (D6); after the trial the web integration tests run only locally
  (T056: Bybit refuses the runners' region every time); the item results are reported one by one.
- Documents: README "Checks: local and on GitHub" with the item table (tested against the list), CLAUDE.md (commands,
  logs, "Git Branches" rewritten), `specs/architecture.md`, the 014 contract note, `specs/README.md`,
  `format-comparison.md` with the Verdict.

**Status**
- Branch `020-github-ci-checks` on the new public repository, pull request #1 into `develop` (ready). Every commit of
  the branch passed the full check in the pre-commit hook (16 items, both integration platforms); the required `ci/*`
  checks pass on GitHub; `ci/test-timing` is informational and fails on slower runners as expected.
- Assertion report: the changes to `scripts/test_git_hooks.sh` (approved in T026) are shell tests outside its scope;
  the Dart assertions changed on the branch are its own new tests. Lock file: no change.
- After this note `ci/session-log` passes; the merge is made on GitHub when every required check is green.

**Next**
1. Merge pull request #1 on GitHub when the owner asks (`gh pr merge 1 --merge`), then `git pull` on `develop`.
2. Decide what to do with `fin_chart-archive` (keep private or delete).
3. Roadmap: more drawing tools (rays, channels) or alert conditions beyond lines; further markets.

## 2026-12-06 Commit checks chosen by the kind of change (021)

**Done**
- Since the 020 note: pull request #1 (020) merged into `develop` on GitHub (`edd6587`); the release pull request #2
  (`develop` -> `main`) merged on GitHub (`5f05c08`) after a rerun of the informational `ci/test-timing`; the old
  private repository `fin_chart-archive` deleted on the owner's confirmation (the pre-rewrite SHAs survive only in
  `docs/history-rewrite.md`).
- Feature `021-commit-checks-by-change` (spec, plan, research D1-D10, contract B/D/H8/L/T/P4, 33 tasks, dual design
  documents; constitution 2.3.0 approved by the owner): the pre-commit hook hands over the parent tree as well;
  `scripts/check.sh` derives the kind of the commit (documents = `.md`, code = everything else; documents only, code
  only, both, none) and runs an item only when the kind includes one of its `changes` (a new field of
  `scripts/check_items.sh`) or the parent tree has no recorded success for it. Other items carry the parent's success as
  `skipped: <kind>; passed on parent tree <tree>`, naming the tree where the item last ran. No kind, and every item
  runs, when the committed tree is `none:<reason>`, the parent is missing or not a tree, or the working tree has
  untracked files or differs from the committed tree; manual runs, `--only`, `scripts/report_checks.sh --run` and
  GitHub always run every item.
- `readme_test`, `check_items_test` and `integration_manifest_test` moved to `test/consistency/` as the new
  `consistency` item (`scripts/test.sh --consistency`; `changes` = both, like `language`). Branch protection of
  `develop` and `main` gained `local/consistency` and `ci/consistency` (applied with the owner's approval).
- Script tests: `test_check_report.sh` 123 cases (kinds, renames, `README.MD`, carried twice, missing or failed parent
  lines, `added-checks-time`, the guard, manual runs, no skip option or variable), `test_git_hooks.sh` 30 cases (parent
  tree on normal, first, amend and merge commits).
- Found on the first commit: `check-report-tests` took 42 s of its 20 s budget. Its 020 cases ran `check.sh` on the real
  repository, where `git diff` on the `/mnt/e` mount takes 1.8-6.5 s, and inside the hook they recorded fake results
  under the real tree. On the owner's choice they now run a copy outside any git repository: 6-7 s, assertions
  unchanged.
- Measured (SC-001, SC-002, `format-comparison.md`): the code commit `7a21390` ran all 16 items in 393 s (`develop`'s
  last full run: 388 s of items, now plus 3 s for `consistency`); the documents-only commit `58dc277` ran
  `consistency` and `language` and carried 14 items: 6 s in the hook.
- Documents: README "Checks: local and on GitHub", CLAUDE.md (commands, logs, layout, automatic checks),
  `specs/architecture.md` (principle, check node, hook edge, decision log), `specs/README.md`, `format-comparison.md`
  with the Verdict, the legacy decision log.

**Status**
- Branch `021-commit-checks-by-change`: all 37 tasks done (T034-T037 added for the verifier fix). The code commit passed
  the full check in the pre-commit hook (16 items, both integration platforms); the documents-only commits ran
  `consistency` and `language` and carried the rest from the code commit's tree.
- Assertion report: 3 changed assertions in `check_items_test` (the item lines gained the `changes` field); lock file:
  no change.
- Pull request #3 into `develop`: every required check green (16 `local/*`, the carried ones as `success`; every
  `ci/*` within 4 minutes; `local/*` within 12 s of the push), GitHub `CLEAN`. The first verification of its head
  `e648333` still said `fail`: `scripts/verify_pr_checks.sh` (020) read the merge state once, before waiting, and
  judged the green head against that stale `BLOCKED`. Fixed on this branch on the owner's choice (contract V6, tasks
  T034-T037: the pull request is read again before every judgement; script test case 119, 124 cases in 7 s).
- The fix commit `d581f05` passed the full check in the hook (16 items, 402 s). Its verification: `pass` (every
  required context present, `local/consistency` and `ci/consistency` included; `ci/*` within 5 minutes, `local/*`
  within 15 s; the merge state read again after the wait, blocked correctly: yes). The informational
  `ci/test-timing` failed on the slower runner as in 020 (not required), leaving the pull request `UNSTABLE` but
  mergeable. This note's own documents-only commit carries every item but `consistency` and `language`.

**Next**
1. Merge the 021 pull request on GitHub when every required check is green and the owner asks, then `git pull`.
2. Roadmap: more drawing tools (rays, channels) or alert conditions beyond lines; further markets.

## 2026-12-07 Vertical movement of the price pane (022)

**Done**
- Since the 021 note: pull request #3 (021) merged into `develop` on GitHub (`c33bdd2`).
- Feature `022-price-vertical-pan`, the first of four requests given together (moon phase marks, vertical date lines,
  this one, daily USDT / USDC issuance and redemption; the owner chose to split them and start here). Spec with the
  owner's two answers (free drag with a threshold; the moved range is not remembered), plan, research D1-D10, contract
  G/L/R/U/D, 25 tasks, dual design documents; committed as `001128d` before implementation.
- `lib/widgets/price_pan.dart` (new, pure): `PriceRange`, `movePriceRange()` (height kept; the lowest price within
  `[min(0, lo), max(lo, 10 × highest high)]`, clamped on the result so the way back has no dead zone), `PricePan`
  (activates past 10 px from the press, then the range shown at that moment moves by the whole vertical distance).
- `ChartFrame.priceRange` and `CandleChartPainter.priceRange` (compared in `shouldRepaint`): `lo` / `hi` are the moved
  range when set, the fitted range is computed only otherwise; painting, hit tests and placing drawings share it.
- `_CandleChartState`: `_movedRange`, `_pan` (only for one pointer in the price pane rows, price axis included, not on
  the selected drawing), cleared by `viewResetCount`; the `price-fit` button (bottom right of the price pane, left of the
  axis, only while moved; tooltip `AppStrings.fitPrices`: `Fit prices to candles`, Traditional Chinese wording awaiting
  the owner's review).
- Found by the tests: the scale recognizer restarts `onScaleStart` when a second pointer joins or lifts, and `_down`
  then holds the second pointer's press, so the chart tracks the pointers down and a gesture that ever had two never
  moves prices (G6). The timing test found vertical frames about 20 % slower than horizontal ones (rebuild of the fit
  button and its tooltip on every frame); the button is now one cached instance and vertical frames cost about
  0.81-0.86 × a horizontal one.
- Tests: `price_pan_test.dart` (17), `chart_frame_test.dart` (+3), `price_pan_flow_test.dart` (24, US1-US3 and the edge
  cases), `price_pan_perf_test.dart` (SC-004). Drawings, the crosshair and alerts needed no code change.
- Documents: `specs/architecture.md` (component diagram, painting, placing and moving a drawing, class diagram,
  Decision Log), `research.md` D7 note, `format-comparison.md` (scope, measurements, Verdict), `legacy-design.md`
  Decision Log, `CLAUDE.md` (layout, tests, "Chart coordinates", roadmap), `specs/README.md` (Implemented).

**Status**
- Branch `022-price-vertical-pan`: all 25 tasks done, not committed yet. `scripts/check.sh` passed every item after each
  phase (T006, T009, T015, T018, T020, integration tests on the emulator and in headless Chrome included); T025 runs it
  on the tree with this note. Assertion report: nothing changed, removed or skipped since `develop`; lock file unchanged.
- No pull request yet.

**Next**
1. Owner: review the Traditional Chinese tooltip of `price-fit` and try the drag on a device or the web build.
2. Commit (the pre-commit hook runs the full check), push, open the pull request into `develop`, merge when every
   required check is green.
3. The other three requests as their own features: moon phase marks, vertical date lines, daily USDT / USDC issuance
   and redemption. A vertical zoom of the price scale stays open (spec, SC-001 restated).

## 2026-12-07 Moon phase marks (023)

**Done**
- Since the 022 note: pull request #4 (022) merged into `develop` on GitHub (`69819b6`).
- Feature `023-moon-phase-marks`, the second of the four requests of 2026-12-07. Spec with the owner's five answers
  (new and full moons only; a small symbol at the bottom of the price pane, no line; one app-wide switch; every mark at
  a fixed size even when they touch; the legend only with the crosshair), plan, research D1-D9, data model, contract
  C/M/L/S, 35 tasks, dual design documents; `/speckit-analyze` (1 high, 3 medium, 4 low) fixed; committed as
  `cdc918d` before implementation.
- Reference table: with the owner's approval, the USNO API was asked once for 2009-2040 (32 requests); the 791 new and
  full moons are the fixture `test/models/fixtures/moon_phases_2009_2040.json` (raw answers in `.dev/023-usno/`).
- `lib/models/moon_phase.dart` (new, pure): Meeus chapter 49 (mean phase, periodic terms, A1-A14) minus ΔT
  (Espenak-Meeus 2005-2050, clamped); against the table the largest difference is 42 s, the mean 16 s (the table is
  to the minute; 10 minutes allowed).
- Chart: `CandleChartPainter.moonPhases` / `moonMarks()` (events of the visible span from the first candle, the empty
  area included, at `xOfTime()`, 8 px above the pane bottom), painted under the candles as a disc (new) or ring (full),
  radius 5; `CandleChart.moonPhases`; the legend's `moon-legend` line (phase name and UTC moment, `formatUtcMoment()`)
  only with the crosshair on a candle whose span (`ChartFrame.slotEnd()`) holds a phase.
- Setting: `AppState.moonPhases` / `setMoonPhases()`, key `moonPhases` outside `IndicatorSetup` (reset and make
  default leave it); `moon-switch` in the indicator sheet after Bollinger Bands; texts in both languages (Traditional
  Chinese wording awaiting the owner's review).
- Tests: `moon_phase_test` (14), `moon_phase_marks_test` (19), `moon_phase_flow_test` (6), `moon_phase_perf_test`
  (2: 1 000 daily candles +91 µs with 68 marks, 1 000 weekly +376 µs with 477 marks, 1 ms allowed), plus store, state,
  texts, format and frame tests. Two mistakes in new tests were fixed during implementation (a ΔT expectation for a
  year outside the clamped range; an ambiguous `BTCUSDT` finder with two markets).
- Documents: `specs/architecture.md` (components, painting, indicator settings, classes, stored data, Decision Log),
  `format-comparison.md` (scope and Verdict: the Spec Kit documents predicted every changed file),
  `legacy-design.md` Decision Log, `CLAUDE.md`, `README.md` feature list, `specs/README.md` (Implemented).

**Status**
- Branch `023-moon-phase-marks`: all 35 tasks done; the implementation is not committed yet. `scripts/check.sh` passed
  every item (16, integration tests on the emulator and in headless Chrome included) after each phase (T002, T005,
  T011, T021, T030); T035 runs it on the tree with this note. Assertion report: nothing changed, removed or skipped
  since `develop`; lock file unchanged.
- No pull request yet.

**Next**
1. Owner: review the Traditional Chinese texts (switch title and hint, phase names) and try the marks on a device or
   the web build.
2. Commit (the pre-commit hook runs the full check), push, open the pull request into `develop`, merge when every
   required check is green.
3. The other two requests as their own features: vertical date lines, daily USDT / USDC issuance and redemption.

## 2026-12-07 Daily stablecoin issuance and redemption (024, in progress)

**Done**
- Since the 023 note: pull request #5 (023) merged into `develop` on GitHub (`0335681`); branch
  `023-moon-phase-marks` deleted locally and on GitHub. The owner had reviewed the 023 Traditional Chinese texts.
- Feature `024-stablecoin-supply-flows`, the last of the four requests of 2026-12-07 ("the daily USDT and USDC issued
  and redeemed amounts, sub-pane"). Spec with the owner's answers (issued / redeemed by default with a net change form;
  USDT and USDC separately in two colours; the MVRV Z legend credits Coin Metrics too, FR-008a), plan, research
  D1-D11, data model, contract S/F/A/P/L/M, 36 tasks, dual design documents; two `/speckit-analyze` rounds (the second
  clean); committed as `cd1d8c2` before implementation.
- Data source probe (owner-approved list, 9 requests; raw answers in `.dev/024-sources/`): Coin Metrics Community
  `IssTotNtv` (coins created, never negative) and `SplyCur` of the multi-chain assets `usdt` / `usdc`; redeemed =
  max(0, created - supply change). DefiLlama gives the supply only (fallback).
- Implemented (uncommitted), tasks T001-T025:
  - Phase 1-2: fixture `test/data/fixtures/coin_metrics_stablecoins.json` (2026-08-01 to 2026-12-06, both coins);
    `lib/models/stablecoin.dart` (`Stablecoin`, `StablecoinSupplyRow`, `StablecoinFlow`, `StablecoinSeries`,
    `stablecoinFlows()`), `lib/models/stablecoin_config.dart` (`StablecoinForm { issuedRedeemed, net }`,
    `StablecoinConfig`), `IndicatorSetup.stablecoins`, `ChartPane.stablecoins` (appended last),
    `OnChainRepository.fetchStablecoinDays()` with `parseStablecoinDays()` in `CoinMetricsRepository` (paging shared
    with MVRV through `_pages()` / `_history()`), `lib/state/stablecoin_feed.dart` (`StablecoinFeed`, hourly reload
    while a coin lacks yesterday), `FakeOnChainRepository` stablecoin support and `stablecoinSeriesOf()`.
  - Phase 3 (US1): `lib/indicators/stablecoin_flows.dart` (`stablecoinForCandles()`, `stablecoinLatest()`,
    `stablecoinBars()`, `stablecoinAxisRange()`); `StablecoinPane` in `candle_chart.dart` (stacked bars, one path per
    coin, zero line, axis labels, legend with day / amounts / loading / retry / "Coin Metrics", legend taps for the
    retry, `_SubPaneLegend.crosshair`); `ChartScreen` and `FinChartApp` wiring; ten `AppStrings` members plus the
    concrete `onChainSource`.
  - Phase 4 (US2): `AppState.setStablecoins()`; `stablecoin-switch` and the `stablecoin-form` segmented button in the
    indicator sheet after MVRV Z.
  - Tests: `stablecoin_test`, `stablecoin_config_test`, `stablecoin_flows_test` (18), `stablecoin_feed_test` (10),
    `stablecoin_pane_test` (10), `stablecoin_flow_test` (7), Coin Metrics additions (SC-001 over 254 recorded days
    plus three days by hand), `AppState` additions; existing full pane-order lists extended with `stablecoins`.

**Status**
- Branch `024-stablecoin-supply-flows`: T001-T025 done, T026-T036 open; implementation not committed.
- `scripts/check.sh` passed every item after phases 1, 2 and 3 (T002, T012, T021). T026 (after US2): every item passed
  except `integration-device`, where the real Bybit API answered `retCode 10006` "Too many visits" (rate limit after
  many check runs that day) in "bybit perpetual candles of BTCUSDT on all five intervals"; unrelated to 024. The rerun
  was stopped by the owner's request before it finished, so T026 is not done.
- Assertion report: 3 changed assertions, all following the new last pane (`indicator_setup_test.dart:109`,
  `pane_order_test.dart:81-82`: MVRV Z second to last, stablecoins last); shown to the owner.
- Process slips in this session: one temporary Dart probe written with Bash (removed at once), a few edits sent before
  their import, and a few English messages to the owner.

**Next**
1. Rerun `scripts/check.sh` for T026 (later, so Bybit's rate limit has reset); mark T026.
2. Phase 5 (US3): T027 widget tests (loading with the gate, failure and `stablecoin-retry`, one request across
   charts, newest candles without a flow), T028 `onchain` integration cases (real history plausibility, negative
   control without `SplyCur`), T029 is implemented already (legend states and taps in T018/T019); T030 check.
3. Phase 6: T031 MVRV Z `mvrv-legend-source` (test then `_SubPaneLegend`), T032 timing test, T033 documents
   (`architecture.md`, `CLAUDE.md`, `README.md`, `specs/README.md`), T034 format comparison, T035-T036.
4. Then commit, push, pull request into `develop`.

## 2026-12-08 Daily stablecoin issuance and redemption (024, complete)

**Done**
- The whole branch `024-stablecoin-supply-flows`: the documents of the 2026-12-07 note (spec, plan, research D1-D11,
  contract, 36 tasks, dual design documents; `cd1d8c2`), T001-T025 of that note (models, Coin Metrics request and
  parser, `StablecoinFeed`, alignment and bars, `StablecoinPane` with its legend, the switch and form in the indicator
  sheet, `setStablecoins()`), and today T026-T036:
  - T026: `scripts/check.sh` rerun, every item passed (Bybit's rate limit of the day before had reset).
  - US3: T027 four widget flows (loading with the candles shown, failure and `stablecoin-retry`, a second chart sharing
    the running load, newer candles without a bar and the latest common day in the legend); T028 two `onchain`
    integration cases (the real history: both coins ≥ 2 500 ascending days, a day within the last 3, last 30 days'
    amounts in [0, 100 B]; negative control: a real answer without `SplyCur` gives no flows); T029 confirmed by them;
    T030 check passed.
  - T031: `mvrv-legend-source` ("Coin Metrics") on the MVRV Z legend in all four states, test first.
  - T032: `test/widget/stablecoin_perf_test.dart` (SC-003 on 1 000 daily and weekly candles). The first runs met the
    1 ms budget with little margin (about 0.84 ms); a probe found `stablecoinAxisRange()` rebuilding the stacked
    segments of every visible candle on each of its three calls per paint. It now sums the stacked extremes directly
    (same results, tests unchanged): about 0.5 ms. Drawing the bars as vertices would save about 0.14 ms more; not
    done (would need the painting tests rewritten).
  - T033: `specs/architecture.md` (component diagram, four flows, three class diagrams, stored data, decision log),
    `CLAUDE.md` (layout, tests, sub-pane convention, market data, roadmap), `README.md`, `specs/README.md`.
  - T034: format comparison filled (scope, `/speckit-analyze` findings of both rounds, verdict: the Spec Kit documents
    predicted the scope almost exactly); `spec.md` and `legacy-design.md` Implemented, divergences recorded.
  - T035: the quickstart's `scripts/test.sh test/widget` runs the timing test beside the others, where it failed
    (about 1.2-1.36 ms); the budget is decided alone (`--timing-only`, 018), so the quickstart gained that command.

**Status**
- Every task of 024 done. `scripts/check.sh` (T036, after the optimisation) passed every item, integration tests on the
  emulator and in headless Chrome included; stablecoin timing alone 0.50 ms (1d) / 0.51 ms (1w) of 1 ms.
- Assertion report: the same 3 changed assertions as before (the default pane order now ends with stablecoins).
- Not committed when this note was written; the pull request into `develop` follows the commit.
- Process slips today: a few English messages between tool calls (restated in Chinese); an analyzer error left for one
  edit while a split change was completed by the next; the analyze-finding count first written short (corrected from the
  previous session's transcript before it was kept); a wrong first attribution of the paint cost (corrected after the
  probe).

**Next**
1. Commit, push, open the pull request into `develop`, merge on GitHub when every required check is green.
2. Owner: try the sub-pane on the web build or a device and review the Traditional Chinese texts.
3. The remaining request of 2026-12-07 as its own feature: vertical date lines. The owner started 024 ahead of it, so
   the 2026-12-07 note calling 024 "the last of the four requests" is wrong: vertical date lines are still open.

## 2026-12-08 Vertical date lines (025)

**Done**
- The whole branch `025-vertical-date-lines`: the automatic half of the 2026-12-07 request "vertical lines by date";
  the owner split it into these separators and a later hand-placed vertical line tool, and chose the period by
  interval and one app-wide switch.
- Documents: spec, plan, research D1-D8, data model, contract (D1-D5, P1-P6, S1-S6, M1), quickstart, dual design
  documents (`5cbc17c`). `/speckit-analyze` found six issues, none critical or high (the lines while a new interval
  loads, FR-004 wording, `dateLineColor` naming, the text tests missing from the plan, a sub-pixel overshoot at the
  right edge, one oversized test task); all fixed, a second round clean (`2ff9ce2`).
- Implementation (26 tasks): `lib/models/date_period.dart` (`DatePeriod`, `datePeriodFor()`, `periodStarts()` by
  calendar arithmetic); `CandleChartPainter.showDateLines` / `dateLines()` / dash, gap, width and colour, painted as one
  `drawRawPoints()` call after the grid and the pane separators and before the per-pane clips, x clamped to the plot;
  `CandleChart.showDateLines`; `AppState.dateLines` / `setDateLines()` and the `dateLines` key; the
  `date-lines-switch` row after the moon phase switch; `dateLinesTitle` / `dateLinesHint` in both languages.
- Tests: `date_period_test` (22), `date_lines_test` (20, P1-P6), `date_lines_flow_test` (5, incl. the interval switch
  while loading), `date_lines_perf_test` (5 intervals), new groups in `settings_store_test`, `app_state_test`,
  `app_strings_test`.
- Documents updated: `specs/architecture.md` (diagrams, flows, classes, stored data, decision log), `CLAUDE.md`,
  `README.md`, `specs/README.md`; format comparison filled (verdict: the Spec Kit documents predicted the scope
  exactly), `spec.md` and `legacy-design.md` Implemented.

**Status**
- `scripts/check.sh` passed every item after each phase (T003, T010, T020), integration tests on the emulator and in
  headless Chrome included; date line cost 0.02-0.06 ms per paint on 1 000 candles (limit 1 ms). The final run (T026)
  follows this note; the assertion report lists no changed assertion.
- Not committed when this note was written; the pull request into `develop` follows the commit.
- Process slips: a few English messages between tool calls (restated in Chinese); an `// ignore:` written into a new
  test and removed in the next edit; two wrong assumptions in new tests (a paint's colour compared as a `Color`; the
  fake repository's candles taken to follow the interval), fixed by correcting the tests' premises, not by loosening
  existing checks.

**Next**
1. Commit, push, open the pull request into `develop`, merge on GitHub when every required check is green.
2. Owner: try the lines on the web build or a device and review the Traditional Chinese texts (`dateLinesTitle` and `dateLinesHint` of
   `AppStringsZhHant`).
3. The other half of the request as its own feature: a hand-placed vertical line drawing tool.

## 2026-12-08 Vertical line drawing tool (026)

**Done**
- 025 merged into `develop` through PR #7 (`f824e6d`, required checks green; the informational `ci/test-timing` failed
  on 017's `watchlist_icons_perf_test`, not 025's); branch `025-vertical-date-lines` deleted locally and on GitHub.
- The whole branch `026-vertical-line-tool`, the hand-placed half of the 2026-12-07 request "vertical lines by date".
  Owner's answers: snapped to candle starts; selected and moved in any pane the line crosses; allowed before the first
  candle. The owner confirmed the design (the label in the time axis labels' format, which is local time; a compact
  drawing row for 360 px phones) by going on to `/speckit-tasks`.
- Documents: spec, plan, research D1-D10, data model, contract (V1-V3, G1-G3, P1-P6, F1-F9, M1), quickstart, dual
  design documents; `/speckit-analyze` found seven issues, none critical or high (lines following the view and
  SC-002 on every interval untested, among others), all fixed; a second round left one table-order nit, fixed
  (`726d18c`).
- Implementation (30 tasks): `VerticalLine` and `DrawingKind.vline` (JSON `vline` with `t`), `ChartFrame.slotStartAt()`
  / `inPlot()`, `hitDrawing()` testing vertical lines first and in every pane; `DrawingTool.vline`, placing on a tap
  in the price pane, moving one slot at a time; `verticalLines()` and a paint pass after the sub-panes under one clip
  of the plot (handle when selected); `verticalLabelRect()` and the time axis label; `tool-vline` (the horizontal
  line glyph turned upright) and compact drawing row buttons; `toolVerticalLine` in both languages.
- Tests: new `vertical_line_test` (18), `vertical_line_flow_test` (12), new groups in `drawing_test`, `chart_frame_test`,
  `settings_store_test`, `app_state_test`, `app_strings_test`, a timing case in `candle_chart_paint_test`. Two existing
  per-kind fixtures (`drawing_test` "the kind matches the JSON type", `app_state_test` "every kind is remembered")
  gained a vertical line when `DrawingKind` grew; their assertions are unchanged.
- Documents updated: `specs/architecture.md` (diagrams, flows, classes, stored data, decision log), `CLAUDE.md` (layout,
  tests, the across-panes exception in "Drawings and alerts", roadmap), `README.md`, `specs/README.md`; format comparison
  filled (verdict: the Spec Kit documents predicted the scope exactly), `spec.md` and `legacy-design.md` Implemented.

**Status**
- `scripts/check.sh` passed every item after each phase (T006, T014, T020, T024), integration tests on the emulator and
  in headless Chrome included; 50 vertical lines with labels add about 0.25 ms per paint (limit 2 ms). The final run
  (T030) follows this note; the assertion report lists no changed assertion.
- T006 first failed on the existing per-kind fixture of `app_state_test` (fixed as above). T024 first failed on 011's
  Fibonacci timing case in `candle_chart_paint_test.dart` by 7 us (2007 / 2000 us) under the load of the full suite
  (alone about 630 us); a rerun without any change passed (1633 us). That file's timing cases run with the other tests,
  not alone like `*_perf_test.dart`; moving them is the owner's call (it changes how an existing check runs).
- Not committed when this note was written; the pull request into `develop` follows the commit.
- Process slips: a few English messages between tool calls (restated in Chinese); T006 marked done before its check had
  finished (reverted, then marked after the rerun passed); three new tests with wrong premises (a drag under the gesture
  slop, slot arithmetic off by one, a rect selector that later also caught the axis label), fixed in the tests.

**Next**
1. Commit, push, open the pull request into `develop`, merge on GitHub when every required check is green.
2. Owner: try the tool on the web build or a device (placing, dragging in the volume pane, the label, a 360 px width) and
   review the Traditional Chinese tool name (`toolVerticalLine` of `AppStringsZhHant`).
3. Owner decision: run the timing cases of `candle_chart_paint_test.dart` alone (as `*_perf_test.dart`), since 011's
   Fibonacci case has little margin under load.
4. `develop` is ahead of `main` by 021-026: a release pull request when the owner wants one.

## 2026-12-08 Timing checks run locally only (027)

**Done**
- 026 merged into `develop` through PR #8 (`9f821ec`, required checks green, the informational `ci/test-timing` still
  running); branch `026-vertical-line-tool` deleted locally and on GitHub.
- The owner asked whether `ci/test-timing` could run locally and only be reported, and chose to also move the paint
  timing cases (item 3 of the 026 note). The whole branch `027-local-timing-checks`:
  - Documents: spec, plan, research D1-D6, data model, contract T1-T6, quickstart, short dual design documents;
    `/speckit-analyze` three rounds (three low issues, then one low issue in a fix, then clean) (`6abdb11`).
  - `scripts/check_items.sh`: `test-timing` "where" `both` → `local`; `--ci-json`, and with it the GitHub matrix,
    leaves it out; `--required develop` / `main` unchanged (compared before and after).
  - `test/consistency/check_items_test.dart`: two added assertions (`test-timing` where `local`; `--ci-json` without
    it), no other change; `README.md` check table row "Runs on GitHub: no".
  - `test/widget/candle_chart_paint_test.dart` renamed to `candle_chart_paint_perf_test.dart` (git rename, a doc
    comment added, tests unchanged): it now runs alone in the timing run. Alone, 011's Fibonacci case adds 642 us of
    its 2 000 us budget (about 1 600-2 000 us among the other tests before).
  - `CLAUDE.md` (test layout), `specs/architecture.md` (decision log), `specs/README.md`, format comparison filled,
    `spec.md` and `legacy-design.md` Implemented.

**Status**
- `scripts/check.sh` passed every item after each phase (T005, T009), integration tests included; the assertion report
  lists no changed assertion. The final run (T014) follows this note.
- Not committed when this note was written; the pull request into `develop` follows the commit. Its checks will show
  no `ci/test-timing` once GitHub runs the workflow from this branch.
- Process slip: an English message between tool calls (restated in Chinese).

**Next**
1. Commit, push, open the pull request into `develop`, merge on GitHub when every required check is green; check that
   the pull request lists no `ci/test-timing`.
2. Owner: if the Problems panel still lists `candle_chart_paint_test.dart`, run "Dart: Restart Analysis Server".
3. Still open from 026: try the vertical line tool, review its Traditional Chinese name; a release pull request
   (`develop` is ahead of `main` by 021-027).

## 2026-12-09 Adjustable pane heights (028)

**Done**
- Release: PR #10 (`develop` into `main`, 021-027) merged on GitHub (`a587087`) after every check went green (CLEAN);
  local `main` fast-forwarded. Before it, `scripts/report_checks.sh 0dd2359` posted the local results of the
  `develop` head (the same tree as the PR #9 head). Branch `027-local-timing-checks` deleted locally and on GitHub.
  The owner tried the 026 vertical line tool and approved its Traditional Chinese name.
- The owner's request had two parts; this branch is the first ("chart heights freely adjustable, with limits"). The
  second, a wallet count sub-pane for BTC and ETH by holding time and holding amount, is a later feature.
- 028 `028-pane-height-resize`: spec with two owner answers (heights app-wide; limits price pane 30-90 %, sub-pane
  8-50 %), plan, research D1-D12, data model, contract B1-B12 / L / S / P, quickstart, dual design documents;
  `/speckit-analyze` two rounds (one high, one medium, two low issues; then clean). The legacy design found the overlap
  of the border zone with the MVRV / stablecoin retry legends (research D12).
- Code: new `lib/models/pane_heights.dart` (`PaneHeights`, limits, `subPaneShare()` / `defaultSubShare()` moved from the
  painter, `resolveSubShares()`, `resizeBorder()`); `PaneLayout(subShares)` with `subPaneHeight(k)` / `borderAt()`
  (the `subHeight` getter removed); `SubPane.pane`; `CandleChart.paneHeights` / `onPaneHeightsChanged`, the border drag
  decided at pointer down, the highlighted border, the `resizeRow` cursor, the double tap by pointer time stamps;
  `AppState.paneHeights` / `setPaneHeights()`, `SettingsStore` key `paneHeights`; `ChartScreen` passes them.
- Design corrections made in the documents before the code: D3 scales only the part of each share above 8 % (whole
  shares could go below the limit); D7 lets the border follow only past the touch slop, so a jittering tap changes
  nothing and counts as a tap.
- Tests: `pane_heights_test` (31), `pane_layout_test` (+10), `settings_store_test` (+3), `app_state_test` (+9),
  `pane_resize_flow_test` (28 flows), `pane_resize_perf_test` (SC-003: a border-drag frame about 0.85 of a pan frame,
  limit 1.1). In `price_pan_flow_test.dart` two gesture positions moved from `subHeight` to `subPaneHeight(0)`; no
  assertion changed.
- Documents: `specs/architecture.md` (principle, components, painting, drawings, the flow "Resizing panes (028)",
  classes, stored data, decision log), `CLAUDE.md`, `README.md`, `specs/README.md`; format comparison filled (verdict:
  the Spec Kit documents predicted every changed file; the legacy document caught the legend overlap), `spec.md` and
  `legacy-design.md` Implemented.

**Status**
- `scripts/check.sh` passed every item after each phase (T008, T016, T022, T025, T027), integration tests on the
  emulator and in headless Chrome included; the assertion report lists no changed assertion. The final run (T032)
  follows this note.
- Not committed when this note was written; the pull request into `develop` follows the commit.
- Process slips: several English messages between tool calls (restated in Chinese); two widget tests had wrong premises
  (a 10 px drag under the touch slop, a double tap on two borders 180 px apart), fixed in the tests.

**Next**
1. Commit, push, open the pull request into `develop`, merge on GitHub when every required check is green.
2. Owner: try resizing on the web build and on a phone (the 24 px zone on a 360 px screen, the cursor with a mouse, the
   double tap).
3. The second part of the request: a wallet count sub-pane (BTC, ETH; by holding time and by holding amount) as feature
   029; it starts with research into a free data source (see the notes of the abandoned 021 LTH / STH research).

## 2026-12-09 Holder supply sub-pane, design and Phase 2 (029, in progress)

**Done**
- 028 merged (PR #11, `b927b11`); its branch deleted. The owner tried the pane resizing and approved it.
- 029 `029-wallet-count-pane` ("wallet chart", BTC and ETH): spec with the owner's answers (coins held per group, not
  wallet counts; holding time split at one year; five balance bands per coin; the balance form for BTC only because no
  keyless source has ETH by balance; ETH a week late on the free plan accepted). Source research: BGeometrics' keyless
  API (`api.bitcoin-data.com`, 10 requests an hour and 15 a day per address, four years of history) has BTC
  `hodl-waves-supply`, six BTC `coins-addr-*` series and ETH `eth-active-1y` × `eth-supply`; Coin Metrics Community
  has none of them. 5 of the day's 15 requests were spent on the research. Plan, research D1-D9, data model,
  contract, quickstart, tasks (44), dual design documents; `/speckit-analyze` three rounds, then clean (`2d1152d`).
- Phase 2 (T003-T012): holder models, `HolderSupplyConfig` in `IndicatorSetup`, `ChartPane.holders` after the
  stablecoin pane, `holderSupplyForCandles()` / `holderAxisRange()`, the `HolderSupplyRepository` interface and a fake,
  `AppState.setHolders()`, texts in both languages (`f5b9f3c`). Five tests that list the whole pane order gained
  `holders` at the end (assertion report: 5 entries, all of this kind).
- Pushed to GitHub; no pull request yet.

**Status**
- `scripts/check.sh` passed every item at T012 and in both pre-commit runs (integration tests included).
- Phase 1 (T001 fixtures, 9 requests; T002) is deferred to a day with the quota unused.
- Note: with the seventh sub-pane kind, seven sub-panes at once now get 8 % each (028's lower limit) instead of the
  equal 50 % share; record it in the 029 decision log.

**Next**
1. First thing on a fresh-quota day: T001 (record the nine answers with `?startday=` about 60 days back), T002.
2. US1 (T013-T023): parsers, `BGeometricsRepository`, `HoldersFeed`, `HoldersPane`, the switch, the web integration
   group `holders` (from then on every `scripts/check.sh` spends one request; a 429 fails as "quota exhausted").
3. US2-US4, performance, documents; owner to review the Traditional Chinese names (`holdersTitle`,
   `holdersFormTime`, `holdersFormAmount` in `AppStringsZhHant`).

## 2026-12-10 Holder supply sub-pane, US1-US3 (029, in progress)

**Done**
- T001: nine BGeometrics answers recorded into `test/data/fixtures/bgeometrics_*.json` (`?startday=2026-10-11`, 9
  requests). BTC series reach 2026-12-08; both ETH series stop at 2026-12-03 with no `delayed` rows (the free plan
  leaves the last 7 days out when `startday` is given); `unixTs` is a string for BTC and a number for ETH (research D1).
- US1 and US2 (T013-T028, `3f20fc9`): `BGeometricsRepository` and its pure parsers (V1-V3 checked day by day on the
  fixtures; a 429 names the exhausted quota), `HoldersFeed` (memory only), `HoldersPane` in `candle_chart.dart`, the
  wiring in `FinChartApp`, `main.dart` and `ChartScreen`, the switch and form buttons in the indicator sheet (disabled
  for other coins; the balance form disabled on ETH, and an ETH setup holding it from "make default" shows the holding
  time). Web integration group `holders` (one request per run, negative control); the 014 wrapper table and
  `integration_manifest_test.dart` gained it (two assertions: the group set and the table length 14 -> 15).
- US3 (T029-T031, `2c5f5f8`): flow tests for the pane order, reset, make default and pane heights; no code change.
- Pushed; no pull request yet.

**Status**
- `scripts/check.sh` passed every item at T002 and T023 and in both code commits (integration tests included).
- Two cancelled pre-commits: the source's hourly limit (10) was hit after the 9 fixture requests; this also showed the
  shared request reporting its failure against the first case after it ended (fixed: each case fails in its own
  zone) and that a browser cannot read the `X-RateLimit-*` headers (the message says so). Once 017's
  `watchlist_icons_perf_test` "offline live" measured 1.112 against 1.10 under load; a lone rerun gave 0.974.
- BGeometrics requests today: about 13 of 15; daily reset at 01:20 UTC.
- Process slips: three edits used a name before its definition (each caught by the hook and fixed at once), and one
  message between tool calls was in English.

**Next**
1. On a fresh-quota day: US4 (T032-T037): stored series, incremental refresh with `startday`, the app-side budget
   (6 an hour, 12 a day).
2. Performance (T038-T039), documents (architecture, README, CLAUDE.md, specs index, decision log with the 8 % note
   for seven sub-panes), format comparison, the handoff note, then the pull request.
3. Owner: review the Traditional Chinese names (`holdersTitle`, `holdersFormTime`, `holdersFormAmount`).

## 2026-12-11 Holder supply sub-pane, US4, performance and documents (029)

**Done**
- US4 (T032-T037, `ced131c`): `SettingsStore` keys `holders.<coin>.<form>` (the stored days) and `holdersRequests`
  (request times); `HoldersFeed` shows the stored days first, asks the source only when the newest day is older than
  expected (BTC yesterday, ETH eight days ago) and the last try is an hour old, from the newest day minus 7, merges and
  stores; an app-wide budget of 6 requests an hour and 12 a day counted across restarts (a load without room fails as
  `budgetUsed` without a request; a failed request still counts). `HolderSupplyRepository` gained `requestCount()` (1 BTC
  by time, 6 BTC by balance, 2 ETH) so the feed needs no knowledge of the source (recorded in data-model.md). Feed tests
  (21), store tests (5) and three flow tests (restart without a request, one form failing, over the budget).
- Performance (T038-T039): `holders_perf_test.dart`, the pane adds 0.13-0.29 ms per paint on 1 000 daily and weekly
  candles in both forms (limit 1 ms).
- Post-implementation `/speckit-analyze` (asked by the owner): eight findings, none critical or high. Fixed: spec text
  left from before the plan (storage, axis), T019 naming `dayNote`, T036 citing `requestCount()`, an unverified sentence
  in format-comparison.md; I2 (a restart could ask again within the hour, since the last try lived in memory) fixed by
  the owner's choice (b): T045-T048 store the last try per series (`holdersAttempts`), and a series without stored days
  tried within the hour shows "unavailable" with the retry (`HoldersFeed.triedRecently`) instead of loading.
- Documents (T040-T043): `specs/architecture.md` (components, flows, classes, stored data, decision log with the 8 % note
  for seven sub-panes), dual design documents (actual changes, verdict, legacy decision log; spec and legacy design
  Implemented), `CLAUDE.md`, `README.md`, `specs/README.md`.

**Status**
- `scripts/check.sh` passed every item at T037, in the US4 commit and at T039 (integration tests included).
- `scripts/check.sh` passed every item at T048 and T044 too; every task of tasks.md (T001-T048) is done. The final
  code commit (`3735441`) passed its pre-commit on the second try: the first failed on a transient "Failed to fetch"
  of the web `holders` group (a `curl` showed 200, and the source had not counted the failed request).
- The owner approved the Traditional Chinese names of `holdersTitle`, `holdersFormTime` and `holdersFormAmount`.
- Pull request into `develop` opened with this note; merged on GitHub once every required check is green.
- BGeometrics requests today: 5 by the checks (T037, the US4 commit, T039, T048, T044); the final commit spends one more.
- The assertion report lists the 6 entries of earlier phases (pane order gained `holders`, wrapper table 14 -> 15);
  US4 changed no existing assertion.
- Process slips: `/speckit-implement` was not invoked for US4-Phase 8 (tasks worked by hand, its pre-checks skipped);
  T034's flow tests were written after T036's implementation; `requestCount()` went into the code before
  data-model.md; a sentence of format-comparison.md was written without checking; four messages between tool calls and
  one thinking block in English (restated in Chinese). From now on every step goes through the Spec Kit skills, and
  drafts are checked with `dart tool/reply_language.dart --file` before they are sent.

**Next**
1. After `/speckit-analyze` (clean on the third round), `/speckit-converge` (converged) and `/speckit-implement`
   (T048, T044): commit, push, and the pull request into `develop` once the owner agrees.
2. Owner: try the pane on a device (stored days survive a restart without a request).

## 2026-12-11 Releases, tags and version numbers: design (030, in progress)

**Done**
- Status check after the 029 merge; a comparison of the remote (sdk-cli) 029 session with the earlier VS Code
  sessions (Spec Kit steps skipped when the instruction was only "continue"; now every step names its skill).
- `/speckit-specify` → branch `030-release-tag-versioning` from `develop` (`94be5fd`): after every merge of `develop`
  into `main` the owner is asked whether it becomes a release. Owner's answers: Q1 A (the merging assistant asks and
  runs `scripts/release.sh`), Q2 A (`0.MINOR.PATCH+BUILD`: feature → MINOR, fixes or documents → PATCH, BUILD + 1, tag
  `v<x.y.z>`, first release `0.2.0+2`), Q3 B (notes plus an APK signed with the debug key, named and described so).
- `/speckit-plan` (`90af57d`): research D1-D10; the version lives only in the tag (D2), which changed FR-007 because
  bumping `pubspec.yaml` would need an extra pull request into the protected `develop` before the decision; APK built
  from the merge commit and checked with `aapt2` / `apksigner`; publication through a draft so nothing is half
  published; decisions as pull request comments, `pending` at session start, a read-only `github-releases` item;
  an About entry in the watchlist menu showing the version or "development build".
- `/speckit-tasks` and three `/speckit-analyze` rounds (`40731c3`): 51 tasks; fixed C1 (SC-003 made testable), C2
  (FR-001 guaranteed by the session-start listing), I1 (branch protection applied right after each new item, T015 and
  T038), F1 / F2 (data-model field citations), I2-I4, U1. Third round: no critical or high finding.

**Status**
- Documents only; both commits passed their pre-commit (`consistency`, `language`; the other items carried from the
  parent tree). No code yet. Branch not pushed; no pull request.
- Open from the analysis: W1 (the dual design documents and the design confirmation are tasks T001-T003 instead of
  steps before `/speckit-tasks`), U2 (the APK's shown version is verified by two linked tests, accepted).
- Process slips: `specs/README.md` row added only during planning; two messages between tool calls in English
  (restated in Chinese).

**Next**
1. `/speckit-implement`, starting with T001-T003: `legacy-design.md`, `format-comparison.md`, then the design summary
   for the owner's confirmation, including the FR-007 change (version only in the tag).
2. T015 and T038 change the branch protection on GitHub: only with the owner's approval.
3. Still open from 029: delete branch `029-wallet-count-pane` (local and GitHub) on the owner's word; the first real
   release (`develop` → `main`) comes after 030 is merged.

## 2026-12-12 Releases, tags and version numbers: implementation (030)

**Done**
- `/speckit-implement`, all 51 tasks of `specs/030-release-tag-versioning/tasks.md`, phase by phase, each phase ending
  with a full `scripts/check.sh` and the owner's go-ahead for the next.
- Phase 1: `legacy-design.md` and `format-comparison.md` (written after the Spec Kit documents, so not an independent
  prediction, analysis W1); the owner confirmed the design including the FR-007 change (version only in the tag,
  spec Clarifications 2026-12-12); `pubspec.yaml` comment.
- Phase 2: `tool/release_plan.dart` (version rule, features from the specification index, proposal, validation, notes,
  command line; 26 tests), `scripts/release.sh` skeleton and `scripts/test_release.sh` (fake gh / flutter / aapt2 /
  apksigner in throwaway repositories), item `release-script-tests` (both, required).
- Phase 3 (US1): `propose`, `decline`, `pending`, `publish` (worktree build of the merge commit, APK checks, draft →
  verified → published, decision comment; every failure before publishing deletes the draft); SessionStart reminder
  (`release.sh pending`, 10 s); CLAUDE.md "Release decision after every merge into `main`".
- Phase 4 (US2): version and APK refusals; `release.sh check` and the item `github-releases` (local, required; exit 3
  = not verified like `github-settings`); About entry in the watchlist menu (`AppVersion`, `FinChartApp.appVersion`,
  three texts in both languages, licences reachable); `docs/RELEASING.md`.
- Phase 5 (US3): contents tests (published notes equal the proposal, exactly one APK, built from the merge commit);
  no script change was needed, the cases were proven by two mutations on a scratch copy.
- Phase 6: `specs/architecture.md` (components, flow "Releasing", classes, stored data, decision log),
  `format-comparison.md` verdict (Spec Kit predicted better; keep both), CLAUDE.md, README, `specs/README.md`.
- Branch protection of `develop` and `main` gained `local/release-script-tests`, `ci/release-script-tests` and
  `local/github-releases` (applied with the owner's approval, `github-settings` passes).
- Found against the real repository: `release.sh pending` exited 128 (under `pipefail` the listing loop ended on an
  older merge without the script); fixed with a test. `release.sh check` on the real GitHub: `ok (0 releases)`.

**Status**
- Every phase's full `scripts/check.sh` passed (T005, T016, T027, T043, T046); T016's first run failed once on a Bybit
  rate limit (`retCode 10006`, service-side, no code change) and passed when run again. The final run (T051) follows
  this note. `test_release.sh` 120 cases, `test_check_report.sh` 127 cases.
- Nothing committed yet on this implementation (the owner commits); new `.sh` files need
  `git update-index --chmod=+x` (`scripts/release.sh`, `scripts/test_release.sh`). Branch not pushed; no pull request.
- `publish` has run only against fakes: the real gh calls (draft lookup by tag, `--draft=false` creating the tag) are
  first exercised by the first real release.
- Process slip: one edit used `_showAbout` before defining it (the hook stopped it; fixed in the next edit).

**Next**
1. Commit (the pre-commit hook runs every item), push, open the pull request into `develop`, merge when every required
   check is green.
2. Then the first release: a pull request `develop` → `main`, merged on GitHub, then `scripts/release.sh propose <pr>`
   and the owner's question (proposal `0.2.0+2`, every feature 001-030).
3. Still open: delete branch `029-wallet-count-pane` (local and GitHub) on the owner's word.

## 2026-12-12 030 merged; bug fix: no forced merge commits on develop and main (031)

**Done**
- 030 merged into `develop` through pull request #13 (`99021e2`), CLEAN with every required check (the new
  `ci/release-script-tests`, `local/release-script-tests` and `local/github-releases` included).
- Found right after: `git pull` on `develop` started a local merge commit and the full pre-merge-commit check, because
  `scripts/install_dev_config.sh` (run in 030 T025) writes `branch.develop` / `branch.main` `mergeOptions = --no-ff` on
  every run; the owner had removed it by hand on 2026-12-06. The pull was stopped (no commit was made); the aborted merge
  had staged exactly `origin/develop`'s tree, so `git reset --soft origin/develop` made the local branch equal GitHub's.
- 031, all Spec Kit steps (`/speckit-specify`, `/speckit-plan`, dual design documents, the owner's design confirmation,
  `/speckit-tasks`, three `/speckit-analyze` rounds (D1 critical: tests for the documents; C1, E1, L1, then I1, A1; the
  third round clean), `/speckit-implement`, 15 tasks):
  - `scripts/install_dev_config.sh` no longer writes `mergeOptions`, removes every value of it on `develop` / `main`,
    sets `pull.ff = only`; header and summary say so.
  - `scripts/test_git_hooks.sh` cases 34-57: the real install script in throwaway repositories with a remote (the
    owner's global git configuration hidden): settings after a fresh, repeated and old-setting run, outside a
    repository, a pull after a remote merge (fast-forward, no commit, no hook), a diverged pull (refused), commits and
    explicit merges on a work branch (hook still runs), CLAUDE.md and the script text.
  - The old script also failed under `set -e` on a key written twice (case 42 before the fix).
  - CLAUDE.md: `git pull --ff-only` after a GitHub merge; architecture Decision Log; format comparison (Spec Kit
    predicted slightly better; keep both).

**Status**
- Every phase's full `scripts/check.sh` passed (T002, T006, T009); the final run (T015) follows this note.
  `git-hook-tests` 54 cases, about 2 s (`added-checks-time` 16 s of 20 s).
- Nothing committed yet on 031; branch not pushed; no pull request.
- The owner's `.git/config` still has the old `--no-ff` until the fixed script runs once (next item).

**Next**
1. Commit, push, pull request into `develop`, merge when every required check is green; then
   `bash scripts/install_dev_config.sh -y` once (removes the old setting, sets `pull.ff only`) and `git pull --ff-only`.
2. The first release: pull request `develop` → `main` (028-031), merged on GitHub, then `scripts/release.sh propose <pr>`
   and the owner's question.
3. Still open: delete branches `029-wallet-count-pane` and `030-release-tag-versioning` (local and GitHub) on the
   owner's word.
