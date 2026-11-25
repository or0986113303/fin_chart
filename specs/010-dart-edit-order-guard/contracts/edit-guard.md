# Contract: Dart Edit Order Guard (010)

Feature: `specs/010-dart-edit-order-guard/` | Entities: [../data-model.md](../data-model.md) | Decisions:
[../research.md](../research.md) | Extends: `specs/004-dev-guardrails/contracts/guardrails.md` (post-edit analysis)

## Hook configuration (`dev_config/claude/settings.json`)

A second `PreToolUse` entry next to the 006 one; the `PostToolUse` entries stay as they are (the analyzer wrapper changes
inside):

```json
"PreToolUse": [
  { "matcher": "AskUserQuestion|Bash", "hooks": [ "... 006 pre_tool_language.sh, unchanged ..." ] },
  { "matcher": "Edit|Write",
    "hooks": [ { "type": "command",
      "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/pre_edit_guard.sh\"", "timeout": 10 } ] }
]
```

`pre_edit_guard.sh` finds the project like the 006 wrappers, sources `scripts/_env.sh`, exits 0 without output when
`dart` is missing, runs `dart "$PROJECT_DIR/tool/edit_guard.dart" --hook pre-edit` with the same stdin, forwards stdout
and always exits 0.

## `tool/edit_guard.dart` modes

| Invocation | Input | Output | Exit |
| --- | --- | --- | --- |
| `--hook pre-edit` | PreToolUse JSON on stdin | nothing, or the deny JSON | always 0 |
| `--analyzer-verdict <file>` | `dart analyze <file>` output saved in `<file>` | nothing (clean / blocking) or the additional-context JSON (information) | 0 clean, 10 information only, 2 blocking |

## Pre-edit check

Input fields read: `tool_name` (`Edit` or `Write`), `tool_input.file_path`, `transcript_path`, `cwd`, `tool_use_id`
(optional). Pass (no output) when any is missing or unreadable, when the path does not end in `.dart`, or when the current
call cannot be found in the transcript (research D1).

Refusal (an earlier `tool_use` of the same `message.id` is an `Edit` or `Write` of the same normalised path):

```json
{ "hookSpecificOutput": {
    "hookEventName": "PreToolUse",
    "permissionDecision": "deny",
    "permissionDecisionReason": "<reason>" } }
```

`<reason>` (English, like every hook text): names the file and says: one Edit or Write per Dart file per message; send
an import or definition first, then the edit that uses it in the next message, after the analyzer result; resend this
change in a later message.

## Post-edit analysis (`dev_config/claude/hooks/post_edit_analyze.sh`)

Unchanged: formatting, `dart analyze <file>`, the log `.dev/logs/analyze-file-latest.log`, exit 0 when the analyzer
reports nothing. Changed: when it reports issues, the wrapper runs `--analyzer-verdict` on the saved output:

| Verdict | Hook result |
| --- | --- |
| 10 (only `unused_import`, `unused_element`, `unused_field`, `unused_local_variable`, `unused_element_parameter` warnings) | exit 0; stdout `{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"<text>"}}` where `<text>` lists the issues as expected until the next edit uses them, and reminds that `scripts/check.sh` still fails on them |
| 2, or the verdict program fails | exit 2 with today's stderr message (the issues, last 40 lines) |

## `CLAUDE.md`

Development Workflow item 6 states: Dart files change only with Edit / Write (unchanged reason: 9p mount); one Edit or
Write per Dart file per message (the pre-edit check refuses more); an import or definition goes in its own edit before
the edit that uses it; a small file with changes far apart may be rewritten with one Write; the five "not used yet"
warnings between such edits are information, errors and other warnings must be fixed before the next edit; the reason
(008 / 009). The hooks section lists `pre_edit_guard.sh`.

## VS Code settings (`dev_config/vscode/settings.json`)

`"remote.restoreForwardedPorts": false`, installed with `scripts/install_dev_config.sh`.
