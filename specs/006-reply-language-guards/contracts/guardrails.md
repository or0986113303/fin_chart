# Contract: Reply-Language Guardrails (006) and Lock File Report

Feature: `specs/006-reply-language-guards/` | Entities: [../data-model.md](../data-model.md) |
Extends: [`specs/004-dev-guardrails/contracts/guardrails.md`](../../004-dev-guardrails/contracts/guardrails.md)

## Hook configuration (`dev_config/claude/settings.json`)

Added next to the 004 entries (the `UserPromptSubmit` reminder and the `Stop` hook stay as they are;
the existing `PostToolUse` entry for `Edit|Write` stays and the new one is a second entry):

```json
"PreToolUse": [
  { "matcher": "AskUserQuestion|Bash",
    "hooks": [ { "type": "command",
      "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/pre_tool_language.sh\"", "timeout": 10 } ] }
],
"PostToolUse": [
  { "matcher": "Edit|Write", "hooks": [ "... 004/005 post_edit_analyze.sh, unchanged ..." ] },
  { "hooks": [ { "type": "command",
      "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/post_tool_language.sh\"", "timeout": 10 } ] }
]
```

Both wrappers find the project like `stop_reply_language.sh` (004), source `scripts/_env.sh`, exit 0
without output when `dart` is missing, run `dart "$PROJECT_DIR/tool/reply_language.dart" --hook pre-tool`
or `--hook post-tool` with the same stdin, forward stdout and always exit 0.

## `tool/reply_language.dart` modes

| Invocation | Input | Output |
| --- | --- | --- |
| no arguments (004, Stop hook) | Stop hook JSON | nothing, or the Stop block JSON |
| `--hook pre-tool` | PreToolUse JSON | nothing, or the deny JSON |
| `--hook post-tool` | PostToolUse JSON | nothing, or the PostToolUse block JSON |
| `--file <path>` (004) | — | verdict line, exit 0 / 1 / 2 |
| `--file <path> --min <n>` | — | verdict line with minimum `n` |

Every hook mode exits 0; invalid input means no output.

## Pre-tool check

Used input fields: `session_id` (string), `tool_name` (string), `tool_input` (object). Deny output, one line:

```json
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"<reason>"}}
```

- `AskUserQuestion` reason: `The question is not in Traditional Chinese. CLAUDE.md requires every question to the user in Traditional Chinese, including the header, the option labels and descriptions. Ask the same question again in Traditional Chinese now, keeping code, commands, paths and identifiers as they are.`
- `Bash` reason: `The command description "<description>" is not in Traditional Chinese. Run the same command again with the description in Traditional Chinese, keeping code, commands, paths and identifiers as they are.`

| Input | Output |
| --- | --- |
| `AskUserQuestion`, all texts English (≥ 30 letters of prose) | deny |
| `AskUserQuestion`, question Chinese, labels English identifiers | nothing |
| the same denied `AskUserQuestion` input again (same session) | nothing |
| `Bash`, description `Run the full check again` | deny |
| `Bash`, description with Han ideographs, or `List files` (< 10 letters), or none | nothing |
| `Read`, `Edit`, ... | nothing |
| `{}`, `not json`, missing `session_id` or `tool_input` | nothing |

## Per-step check

Used input fields: `session_id`, `transcript_path`. Block output, one line:

```json
{"decision":"block","reason":"<reason>"}
```

Reason: `These messages to the user were not in Traditional Chinese: "<passage 1>" / "<passage 2>". CLAUDE.md requires every message to the user, including messages between tool calls, in Traditional Chinese. Write your next messages in Traditional Chinese, keeping code, commands, paths and identifiers as they are.`
(passages: up to 3, each the first 120 characters with `…` when cut, newlines replaced by spaces).
When failing blocks include thinking, those passages are prefixed `thinking: ` and the reason adds:
`CLAUDE.md asks for visible thinking in Traditional Chinese too.`

| Situation | Output |
| --- | --- |
| new English text block since the last check | block JSON quoting it |
| new non-empty English thinking block | block JSON quoting it with `thinking: ` |
| empty (redacted) thinking block | never judged |
| new text blocks all Chinese, short, or only code | nothing |
| the same English block at the next step | nothing (already judged) |
| first run in a session, unreadable state file, or transcript shorter than the stored offset | judges only the current turn |
| transcript missing / unreadable, bad JSON lines | nothing for the unreadable part |
| sidechain (sub-agent) text, tool results | never judged |

## End-of-turn check (Stop, extended)

| Situation | Output |
| --- | --- |
| `stop_hook_active: true` | nothing (004) |
| transcript readable, some text of the turn English | Stop block JSON with reason below |
| transcript readable, all texts of the turn pass | nothing |
| transcript unreadable or missing | 004 behavior on `last_assistant_message` |

Reason: `Some of your messages in this turn were not in Traditional Chinese: "<passage 1>" / ... CLAUDE.md requires every message to the user in Traditional Chinese. Reply once more in Traditional Chinese: restate briefly what those messages said, keeping code, commands, paths and identifiers as they are; do not repeat tool calls.`
(up to 5 passages, 120 characters each). When only the final reply is English, the 004 reason
(`sendBackReason`) is used unchanged.

## Lock file report (`tool/lock_report.dart`, `scripts/lock_report.sh`)

`scripts/check.sh` runs it after the assertion report, writes `.dev/logs/lock-latest.log` and prints:
`lock file: report only (<first line without the [lock] prefix>) -> .dev/logs/lock-latest.log`; the check's
exit code ignores it.

```text
[lock] No pubspec.lock change since HEAD.
[lock] pubspec.lock changed with pubspec.yaml (expected): 2 packages
  + web_socket 1.0.1
  ~ jni 1.1.2 -> 1.2.1
[lock] pubspec.lock changed WITHOUT a pubspec.yaml change: review before committing: 1 package
  ~ jni 1.1.2 -> 1.2.1
[lock] Not a git repository or no HEAD; nothing to compare.
```

`+` added, `-` removed, `~` changed; sorted by package name; checksum-only changes are not listed (when
only checksums changed, the first line is `[lock] pubspec.lock changed, but no package version changed.`).
Any argument is a usage error (exit 2); every report outcome exits 0.
