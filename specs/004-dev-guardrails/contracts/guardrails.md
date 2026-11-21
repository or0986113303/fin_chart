# Contract: Development Guardrails

Feature: `specs/004-dev-guardrails/` | Entities and constants: [data-model.md](../data-model.md)

## Hook configuration (`dev_config/claude/settings.json`)

Added next to the existing `SessionStart`, `SessionEnd` and `PostToolUse` entries; installed into
`.claude/settings.json` by `scripts/install_dev_config.sh`.

```json
"UserPromptSubmit": [
  { "hooks": [ { "type": "command",
    "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/prompt_language_reminder.sh\"",
    "timeout": 5 } ] }
],
"Stop": [
  { "hooks": [ { "type": "command",
    "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/stop_reply_language.sh\"",
    "timeout": 15 } ] }
]
```

## Prompt reminder (`prompt_language_reminder.sh`)

- Input: hook JSON on stdin (ignored). Output: exactly this line on stdout, exit code 0:

  `Reminder (CLAUDE.md "Response Language"): reply to the user in Traditional Chinese, including short messages between tool calls; keep code, commands, paths and identifiers as they are.`

## Stop hook (`stop_reply_language.sh` → `tool/reply_language.dart`)

- Input on stdin: the Claude Code Stop hook JSON; used fields: `stop_hook_active` (bool),
  `last_assistant_message` (string). Other fields are ignored.
- The Stop wrapper finds the project from `CLAUDE_PROJECT_DIR`, or else by walking up from its own
  directory to the first directory that contains `scripts/_env.sh`. A fixed `../..` (as in
  `post_edit_analyze.sh`) resolves to the root only from the installed `.claude/hooks/`, but to `dev_config/`
  from `dev_config/claude/hooks/`, where the tests run it (found during implementation, T005). The reminder
  wrapper needs no project path.
- The Stop wrapper sources `"$project/scripts/_env.sh"`, exits 0 without output when `dart` is not on `PATH`, otherwise runs
  `dart "$PROJECT_DIR/tool/reply_language.dart"` with the same stdin, forwards its stdout, and exits 0 whatever
  the program's exit code.
- Output when the verdict is send back (reason `english`), one line on stdout:

  ```json
  {"decision":"block","reason":"<sendBackReason>"}
  ```

  `sendBackReason` = `The final reply has no Traditional Chinese prose. CLAUDE.md requires every reply to the user in Traditional Chinese. Rewrite the same reply in Traditional Chinese now, keeping code, commands, paths and identifiers as they are; do not repeat tool calls.`
- Output in every other case: nothing (Claude Code ends the turn).

| Input | Output |
| --- | --- |
| `{"stop_hook_active": true, "last_assistant_message": "<English prose>"}` | nothing |
| `{"stop_hook_active": false, "last_assistant_message": "<English prose, >= 30 letters>"}` | block JSON |
| `... "last_assistant_message": "<prose with a Han ideograph>"` | nothing |
| `... "last_assistant_message": "Done."` | nothing |
| `... "last_assistant_message": "<only a fenced code block>"` | nothing |
| `{}`, `[]`, `not json`, empty stdin, `"last_assistant_message": 3` | nothing |

## Reply check CLI (manual use)

`dart tool/reply_language.dart` without arguments: Stop hook mode as above (exit 0).

`dart tool/reply_language.dart --file <path>`: judges the file content as a reply and prints one line,
exit 0 for pass, 1 for send back, 2 for usage or I/O errors:

```text
pass (chinese): han=12 latin=40
pass (tooShort): han=0 latin=5
send back (english): han=0 latin=212
```

## Assertion report CLI (`tool/assertion_report.dart`)

`dart tool/assertion_report.dart` in the repository root (the tests pass a working directory to
`runAssertionReport(args, out, err, workingDirectory:)`, which returns `Future<int>`; data-model.md "Report
functions"). No options; any argument is a usage error (exit 2). Exit code 0 for every report outcome.
A detached `HEAD` is treated as a feature branch: it is compared with the merge-base of `develop`.

### Report format

The first line is the summary; `<base>` is the abbreviated merge-base commit.

```text
[assertions] On develop: no feature branch to compare.
[assertions] On main: no feature branch to compare.
[assertions] No develop branch: cannot find the starting point.
[assertions] git failed: <first line of git's error output>
[assertions] None changed, removed or skipped since develop (<base>, uncommitted changes included).
[assertions] 4 changed, removed or skipped since develop (<base>, uncommitted changes included):
changed assertion test/indicators/bollinger_test.dart:42
  -42: expect(r.upper[19], closeTo(expected, 1e-9));
removed test case test/state/app_state_test.dart:77
  -77: test('label is shown', () {
removed assertion test/widget/old_flow_test.dart:15 (file deleted)
  -15: expect(
  -16:   find.text('x'),
  -17:   findsOneWidget,
  -18: );
skip added test case test/widget/app_flow_test.dart:120
  +120: }, skip: true);
```

- One block per `AssertionChange`, ordered by path, then first line; the header is
  `<changed|removed|skip added> <assertion|test case|group> <path>:<first reported line>[ (file deleted)]`.
- Each removed line of the range is printed as `  -<old line>: <old content without trailing whitespace>`;
  the added skip line as `  +<new line>: <new content without trailing whitespace>`.
- Added assertions and test cases, removed lines outside assertions and test case lines, `skip` in comments
  or strings, unchanged existing skip markers, and renames without content changes produce nothing.

## Report wrapper (`scripts/assertion_report.sh`)

Sources `scripts/_env.sh` relative to its own location (like the other scripts), runs the CLI in `$PROJECT_DIR`, writes stdout and stderr to
`.dev/logs/assertions-latest.log`, prints the log, and always exits 0. When `dart` is missing it writes and
prints `[assertions] dart not found: report skipped.`

## Full check (`scripts/check.sh`)

- Runs `scripts/assertion_report.sh` after the language check tests; its output appears before the results.
- Adds the result line `assertions: report only (<summary without "[assertions] ">) -> .dev/logs/assertions-latest.log`.
- The exit code remains `analyze && test && language && language-check tests`; the report is not part of it.

## Written conventions (`CLAUDE.md`)

| Rule | Location | Content |
| --- | --- | --- |
| Analyzable intermediate edits (FR-009) | "Development Workflow", step 6 | every Edit / Write leaves the Dart file analyzable: an import together with its first use, definitions before or with their uses, large changes as one Write; an analyzer error reported by the hook is fixed before the next edit; reason: the 003 lapse of continuing past hook errors hides real errors among expected ones |
| Own check run (FR-010) | "Development Workflow", step 2 | a task or step that says to run `scripts/check.sh` is done only after its own run, even if an earlier run passed and nothing seems to have changed; reason: the state changes between tasks (003 T002) |
| Temporary files (FR-011) | "Implementation Conventions" | files the assistant writes by hand go to the session scratchpad or `.dev/`, never to `/tmp` or other system folders; fixtures created and deleted by tests are not covered; reason: files outside the scratchpad are not cleaned up and are not visible to the owner |
| Hooks and report (FR-012) | hooks paragraph after the workflow, commands table, logs list, Architecture tree | the reminder and Stop hooks, what they do and that they never block; `scripts/assertion_report.sh` and its log |
