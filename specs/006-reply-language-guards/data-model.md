# Data Model: Reply-Language Guardrails Beyond the Final Reply, and a Lock File Report

**Feature**: [spec.md](spec.md) | **Research**: [research.md](research.md)

Development tooling only: no app code, no `SettingsStore` key. Everything below lives in `tool/` (Dart,
tested in `test/tool/`) and in git-ignored files under `.dev/`.

## Judgment (`tool/reply_language.dart`, extended)

| Member | Change | Rule |
| --- | --- | --- |
| `minLatinLetters = 30` | unchanged | replies, messages, questions |
| `minDescriptionLetters = 10` | new | command descriptions (research Decision 4) |
| `replyVerdict(String text, {int minLatin = minLatinLetters})` | new optional parameter | 004 rule with the given minimum |
| `ReplyReason` | unchanged (`chinese`, `tooShort`, `english`, `alreadySentBack`, `unreadable`) | |

## Transcript (`tool/transcript.dart`, new)

| Member | Meaning |
| --- | --- |
| `AssistantBlock { String uuid, BlockKind kind, String text }` | one non-sidechain assistant content block; `BlockKind` = `text` or `thinking` |
| `TranscriptChunk { List<AssistantBlock> blocks, int endOffset }` | blocks read from a byte offset to the last complete line |
| `readTranscript(String path, {int from = 0})` → `TranscriptChunk?` | `null` when the file cannot be read; a line that is not JSON or not an assistant line is skipped; a trailing partial line is not consumed (`endOffset` stops before it) |
| `currentTurnStart(String path)` → `int?` | byte offset just after the last real user prompt (0 when there is none); `null` when unreadable; used by the reset rule (added in implementation, T005) |
| `currentTurnTexts(String path)` → `List<AssistantBlock>?` | the `text` blocks after the last real user prompt (`type: "user"`, not `isMeta`, content not only `tool_result`); `null` when unreadable |

Rules: `isSidechain: true` lines are skipped; only `type: "assistant"` lines count; empty `thinking` blocks
are skipped; block order is file order.

## Hook state (`.dev/hooks/<session_id>.json`)

Entity `HookState { int? offset, List<String> denied }`:

| Field | Type | Meaning |
| --- | --- | --- |
| `HookState.offset` | int ≥ 0, or `null` | transcript bytes already judged by the per-step check; `null` when the state is missing or invalid (reset rule) |
| `HookState.denied` | list of strings, at most 50 | 64-bit FNV-1a (hex) of `tool_name` + canonical JSON of `tool_input` (keys sorted), stopped once |

Reset rule (one rule for three cases): when the state file is missing, unreadable or invalid, or the
transcript is shorter than `HookState.offset`, the per-step check judges from the start of the current
turn (the line after the last real user prompt) and `HookState.denied` starts empty; earlier turns are
never reported. A write failure is ignored (the check still passes or reports this once).

```mermaid
stateDiagram-v2
  [*] --> fresh: no / unreadable state file
  fresh --> tracking: judge from the start of the current turn, store offset = end of transcript
  tracking --> tracking: next step: judge blocks in [offset, end), store end
  tracking --> fresh: transcript shorter than offset (new file)
  tracking --> tracking: PreToolUse deny: add hash to denied (keep 50)
```

## Pre-tool check (stop a question or a command)

| Tool | Texts judged | Minimum | Verdict |
| --- | --- | --- | --- |
| `AskUserQuestion` | every `questions[].question`, `header`, `options[].label`, `options[].description`, joined with newlines | 30 | deny when `english` |
| `Bash` | `description` (absent or empty → pass) | 10 | deny when `english` |
| anything else | — | — | pass |

A deny is skipped (pass) when the input's hash is already in `denied`; otherwise the hash is added.

```mermaid
flowchart TD
  I["PreToolUse JSON on stdin"] --> P{"parsable, tool AskUserQuestion or Bash?"}
  P -- no --> PASS["print nothing (pass)"]
  P -- yes --> T["collect texts, replyVerdict(joined, minLatin)"]
  T --> E{"english?"}
  E -- no --> PASS
  E -- yes --> H{"hash in denied?"}
  H -- yes --> PASS
  H -- no --> D["add hash; print deny JSON with the rewrite reason"]
```

## Per-step check (after each tool)

```mermaid
flowchart TD
  I["PostToolUse JSON: session_id, transcript_path"] --> S["load state (offset)"]
  S --> R["readTranscript(path, from: offset, or the start of the current turn per the reset rule)"]
  R --> U{"readable?"}
  U -- no --> PASS["print nothing"]
  U -- yes --> J["judge each new text and non-empty thinking block (30)"]
  J --> W["store offset = endOffset"]
  W --> F{"any english?"}
  F -- no --> PASS
  F -- yes --> B["print block JSON: reason quoting up to 3 passages (120 chars each)"]
```

First run of a session (no state file): `offset` = start of the current turn, so earlier turns are never
reported.

## End-of-turn check (Stop, extended)

- `stop_hook_active: true` → pass (004).
- `transcript_path` readable → judge every block of `currentTurnTexts` (30); any `english` → send back
  with up to 5 quoted passages (120 characters each).
- Otherwise → 004 behavior on `last_assistant_message`.

## Lock file report (`tool/lock_report.dart`, new)

| Member | Meaning |
| --- | --- |
| `Map<String, String> lockVersions(String lockContent)` | `name → version` of the `packages:` section; empty map for unparsable content |
| `LockChange { String name, String? before, String? after }` | added (`before == null`), removed (`after == null`) or changed |
| `List<LockChange> lockChanges(Map before, Map after)` | sorted by name; equal versions omitted |
| `runLockReport(List<String> args, StringSink out, StringSink err, {String? workingDirectory})` → `Future<int>` | prints the report; 0 for every report outcome, 2 for arguments, as `runAssertionReport` |

Report states: no lock change; lock changed with `pubspec.yaml` changed (expected); lock changed without a
`pubspec.yaml` change (listed for review); no `HEAD` / not a git repository (one line, exit 0).
