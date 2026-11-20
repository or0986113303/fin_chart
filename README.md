# fin_chart

A Flutter market chart app (Android + Web) whose feature set follows the TradingView mobile app.

- Watchlist: search, add and remove symbols (currently Binance spot, e.g. BTCUSDT)
- Candlestick chart: 15m / 1h / 4h / 1d / 1w, drag to scroll, pinch or mouse wheel to zoom, long press for the crosshair
- Indicators: moving averages (MA / EMA, any period and color), Bollinger Bands, volume, Delta / CVD, RSI, MACD; the pane order can be changed
- The watchlist and indicator settings are saved on the device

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

## 2. Daily development

In VS Code (the lower left corner shows "WSL: Ubuntu"):

| Action | How |
| --- | --- |
| Analyzer + tests + language check | `Ctrl+Shift+P` → "Tasks: Run Test Task", or `scripts/check.sh` in a terminal |
| Tests only | Task "Test: unit and widget tests", or `scripts/test.sh` |
| Analyzer only | Task "Analyze: analyzer", or `scripts/analyze.sh` |
| Auto-fix lints | Task "Analyze: auto-fix, then analyze", or `scripts/analyze.sh --fix` |
| Run on Web | F5 with "fin_chart: Web (no debugging, reload-safe)", then open http://localhost:8080 in a Windows browser |
| Run on Android | Connect a device, then F5 with "fin_chart: Android" |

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

## 3. Running on an Android device

WSL cannot use the Windows Android emulator directly; wireless debugging on a real device is recommended:

1. Phone: Developer options → Wireless debugging → "Pair device with pairing code".
2. WSL: `adb pair <phone IP>:<pairing port>`, enter the code; then `adb connect <phone IP>:<connection port>`.
3. Once `flutter devices` lists the phone, press F5 with "fin_chart: Android" or run `flutter run`.

To build only the APK: `flutter build apk --debug`; the output is
`build/app/outputs/flutter-apk/app-debug.apk`.

## 4. Layout

```
bootstrap.sh          one-time WSL setup
CLAUDE.md             project guide and development workflow for Claude Code
.specify/             Spec Kit: constitution, templates (with project overrides), scripts, git extension
specs/                architecture, feature specifications (NNN-slug/), legacy design documents
docs/SESSION_LOG.md   handoff notes
scripts/              check / test / analyze / check_language / session_show / install_dev_config / speckit_sync
dev_config/claude/    Claude Code settings, hooks and skills (installed into .claude/)
dev_config/vscode/    tasks, launch configurations, recommended extensions (installed into .vscode/)
dev_config/git/hooks/ git hooks (used in place through core.hooksPath)
lib/  test/           code and tests (architecture in CLAUDE.md and specs/architecture.md)
```

## 5. Known limitations

- Market data comes from the public Binance API (no key) and is refreshed manually; live streaming is not implemented yet.
- For development and learning only; not investment advice.
