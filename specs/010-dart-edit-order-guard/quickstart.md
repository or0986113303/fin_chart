# Quickstart: Dart Edit Order Guard (010)

Feature: [spec.md](spec.md) · Contract: [contracts/edit-guard.md](contracts/edit-guard.md)

## 1. Automated checks

```sh
scripts/test.sh test/tool        # includes test/tool/edit_guard_test.dart
scripts/check.sh                 # analyzer + all tests + language check, zero issues
```

## 2. Install and start a new session

```sh
scripts/install_dev_config.sh -y   # copies the hooks and the VS Code settings
```

Hooks load at session start: close the Claude Code session and start a new one.

## 3. Manual checks with the assistant (new session)

1. **Refusal** (story 1): ask the assistant to send two Edits of one Dart file in one message (for example two comment
   changes in a scratch file under `.dev/`): the second is refused with the reason naming the file; the first is applied.
   Also confirms research D1 live (the call is found with or without `tool_use_id`).
2. **Different files** (story 1 scenario 2): two Edits of two Dart files in one message: both applied.
3. **Next message** (story 1 scenario 3): the refused change sent alone afterwards: applied.
4. **Information only** (story 2): an Edit that adds an unused import alone: the assistant receives the additional
   context, no block; an Edit that uses an undefined name: blocked as before; `scripts/check.sh` with the unused import
   left in place: fails.

## 4. Forwarded ports (story 4)

5. Start the web debug configuration, stop it, open the Ports view (its ports are listed), run "Developer: Reload
   Window": the list no longer holds them. Start web debugging again: the app opens in the Windows browser. If the list
   is not cleared, the workspace value is ignored (research D7 risk): add the setting to the user settings and record
   it in `CLAUDE.md`.

## 5. Timing

6. `time (dart tool/edit_guard.dart --hook pre-edit < <hook input>)` with this session's transcript: under 0.5 s
   (SC-003).
