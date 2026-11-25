# Data Model: Dart Edit Order Guard (010)

Feature: [spec.md](spec.md) · Decisions: [research.md](research.md)

No app data and no stored settings change. The entities below are what `tool/edit_guard.dart` reads.

## ToolCall (a `tool_use` block of the transcript)

| Field | Source | Meaning |
| --- | --- | --- |
| `messageId` | line `message.id` | the assistant message the call belongs to (calls sent together share it) |
| `toolUseId` | block `id` | the call's id (`toolu_...`) |
| `name` | block `name` | `Edit`, `Write`, `Bash`, ... |
| `input` | block `input` | the call's input; `file_path` for Edit / Write |
| `lineIndex` | position in the transcript | order of the calls within the message |

Rule: a call is refused when its `name` is `Edit` or `Write`, its normalised `file_path` ends in `.dart`, and an earlier
call (smaller `lineIndex`) with the same `messageId` and a `name` of `Edit` or `Write` has the same normalised path.

## AnalyzerIssue (a line of `dart analyze` output)

| Field | Example |
| --- | --- |
| `severity` | `error`, `warning`, `info` |
| `location` | `lib/a.dart:3:8` |
| `message` | `Unused import: 'b.dart'.` |
| `code` | `unused_import` |

Verdict: clean (no issues), information only (every issue a `warning` whose code is one of the five "not used yet"
codes), blocking (anything else, including a line that looks like an issue but cannot be parsed).
