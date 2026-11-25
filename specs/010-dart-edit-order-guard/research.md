# Research: Dart Edit Order Guard and Port Forwarding Cleanup

Feature: [spec.md](spec.md) · Plan: [plan.md](plan.md)

## Decision 1: Recognising "the same assistant message"

- **Finding** (this session's transcript, 2026-11-25, 2031 lines, 31 assistant messages with more than one tool call):
  every `tool_use` block of one assistant message is its own JSONL line of type `assistant`; all of them carry the same
  `message.id` (and `requestId`), and they are written one after the other before the first `tool_result` line. Example:
  lines 1659 and 1660 (`msg_011ChPRrTncZL9wGv3hz2rho`: an Edit and a Bash), then line 1661 the result of the first.
- **Decision**: the check before an Edit / Write of a `.dart` file reads the transcript (`transcript_path` of the hook
  input), finds the line of the current call and refuses it when an **earlier** `tool_use` line with the same
  `message.id` is an `Edit` or `Write` of the same normalised path. The current call is identified by `tool_use_id`
  when the hook input carries it, otherwise as the last `tool_use` line whose `name` and `input` equal the hook's
  `tool_name` and `tool_input` (exact JSON equality); when neither finds it, the call passes (FR-003).
- **Rationale**: the message id is exactly the "sent at the same time" unit of the spec; only earlier blocks count, so the
  first of a batch always passes, whatever is written after it.
- **Alternatives considered**: a state file of the last edited path and time (refuses legitimate edits in the next
  message when they are quick, and needs cleanup); counting tool results since the last assistant text (does not
  separate two messages without text between them).
- **Unverified here**: whether `PreToolUse` input carries `tool_use_id` (hooks registered mid-session only load in a new
  session); the input-equality fallback covers both cases, and quickstart step 1 checks it live.

## Decision 2: Reading the transcript cheaply and without state

- **Decision**: read the transcript from the end in growing chunks (64 KB, doubling) until the current call's line and
  the first line of its message are inside the chunk, then parse only complete lines of that chunk; no state file
  (FR-003: nothing can refuse a call in a later message). Unreadable file, unreadable lines or a missing message id:
  pass.
- **Rationale**: the transcript of a long session is several MB (5.7 MB here); the current message is always at the end.
  006 measured 0.23–0.33 s for a Dart hook including VM start-up, inside SC-003's 0.5 s.
- **Alternatives considered**: reading the whole file (grows with the session); the offset state of 006 (state is what
  FR-003 avoids).

## Decision 3: Path normalisation

- **Decision**: a path is resolved against the hook input's `cwd` (or the project directory) when relative, then `.` and
  `..` segments are removed and repeated separators collapsed; comparison is exact on the result. Only paths ending in
  `.dart` are checked.
- **Rationale**: the Edit tool requires absolute paths, so this mainly guards against `./` and `..` spellings (spec edge
  case); no package is needed (`tool/` uses only `dart:io` / `dart:convert`).

## Decision 4: Which analyzer warnings are information only

- **Decision**: after an Edit / Write of a `.dart` file the analyzer output is classified line by line
  (`<severity> - <file>:<line>:<col> - <message> - <code>`): when every issue is a `warning` with a code in
  {`unused_import`, `unused_element`, `unused_field`, `unused_local_variable`, `unused_element_parameter`}, the hook
  passes and gives the list to the assistant as additional context; otherwise (any error, any other warning or info, or
  output it cannot classify) it blocks exactly as today. The classification runs only when `dart analyze` reported
  issues, so a clean file costs nothing extra; with issues it adds one start of the verdict program, at most 0.5 s
  (SC-003).
- **Rationale**: these five codes are what "definition first, use in the next edit" produces for one step; everything
  else still stops the assistant. `scripts/check.sh` is untouched, so a leftover unused element still fails the full
  check (FR-005, Constitution III).
- **Alternatives considered**: ignoring every warning in the hook (hides real problems such as `dead_code`); a time
  window (an unused import still unused after the next edit is not blocked earlier anyway, and the full check catches
  it).

## Decision 5: How the information reaches the assistant

- **Decision**: `PostToolUse` JSON on stdout with `hookSpecificOutput.additionalContext` (`hookEventName:
  "PostToolUse"`) and exit 0: the assistant sees "expected until the next edit uses it: ..." without a block. Blocking
  keeps the current exit 2 with the message on stderr.
- **Rationale**: the same channel Claude Code shows as "PostToolUse hook additional context" (seen in this session for
  the formatter note); a block would make the assistant "fix" an import by deleting it.

## Decision 6: Where the logic lives

- **Decision**: a new Dart program `tool/edit_guard.dart` with two modes: `--hook pre-edit` (hook JSON on stdin; prints
  the deny JSON or nothing; always exit 0) and `--analyzer-verdict <file>` (analyzer output in a file; exit 0 = clean,
  10 = information only with the additional-context JSON on stdout, 2 = blocking). Two thin wrappers in
  `dev_config/claude/hooks/`: the new `pre_edit_guard.sh` and the changed `post_edit_analyze.sh`. Tests in
  `test/tool/edit_guard_test.dart`: unit tests of the decisions and end-to-end runs of both wrappers with fake
  transcripts (as `test/tool/reply_language_test.dart` does).
- **Rationale**: same layout as 004 / 006 (`tool/reply_language.dart` + wrappers); logic testable without Claude Code
  (FR-008); reuses `tool/transcript.dart` style but needs the `tool_use` blocks, which that reader skips, so the guard
  has its own small line reader.
- **Alternatives considered**: Python in the wrapper (untested by `flutter test`); extending `reply_language.dart`
  (unrelated concern, already 900+ lines of tests).

## Decision 7: Forwarded ports

- **Finding**: Dart-Code 3.146.0 `exposeUrl()` calls `vscode.env.asExternalUri()` for the VM service, DTD, DevTools and
  the web server; VS Code lists those as "User Forwarded" and never closes them when the process ends. The VS Code
  server's `TunnelModel` stores the forwarded ports and restores them on the next window when
  `remote.restoreForwardedPorts` is true (default), for up to two weeks (`RESTORE_EXPIRATION_TIME`). No command or
  setting closes forwarded ports that no process uses, and nothing in WSL can reach the list.
- **Decision**: `"remote.restoreForwardedPorts": false` in `dev_config/vscode/settings.json` (installed to
  `.vscode/settings.json`). A window reload then starts with no forwarded ports; Dart-Code forwards the ports of each
  new debug session again, so debugging is unaffected.
- **Risk**: the setting's registration (and so its scope) lives in the Windows-side workbench and could not be read
  here; if a workspace value is ignored, quickstart step 5 shows it and the setting goes to the owner's user settings
  instead (documented in `CLAUDE.md`).
- **Alternatives considered**: `remote.autoForwardPorts: false` (does not affect ports forwarded through the API, and
  would stop other automatic forwarding); a pre-launch task (cannot reach the list).

## Decision 8: Verification

- **Decision**: unit and end-to-end tests of `tool/edit_guard.dart` with fake transcripts built from the real line shape
  (Decision 1) and with recorded analyzer outputs; manual checks in a new session (quickstart): a batch of two Edits of
  one Dart file is refused at the second, an import-first edit shows the information-only context, a window reload
  clears the Ports view.
