# Data Model: Development Guardrails

Feature: `specs/004-dev-guardrails/` | Plan: [plan.md](plan.md) | Decisions: [research.md](research.md)

No app data and no settings keys change. The entities below are the values of the two development tools.
Constants are defined once here; other documents reference them.

## Reply check (`tool/reply_language.dart`)

### Constants

| Name | Value | Source |
| --- | --- | --- |
| `minLatinLetters` | `30` | research Decision 4 |
| `hanRanges` | `(0x3400, 0x4dbf)`, `(0x4e00, 0x9fff)`, `(0xf900, 0xfaff)` | research Decision 3 |
| `sendBackReason` | the instruction text, see [contracts/guardrails.md](contracts/guardrails.md) "Stop hook" | FR-002 |

### `ReplyReason` (enum)

| Value | Verdict | When |
| --- | --- | --- |
| `chinese` | pass | the prose contains at least one Han ideograph |
| `tooShort` | pass | no Han ideograph and fewer than `minLatinLetters` ASCII letters |
| `english` | send back | no Han ideograph and at least `minLatinLetters` ASCII letters |
| `alreadySentBack` | pass | hook input has `stop_hook_active: true` |
| `unreadable` | pass | hook input is not a JSON object, or `last_assistant_message` is missing, not a string or empty |

### `ReplyVerdict` (final class)

| Field | Type | Rule |
| --- | --- | --- |
| `reason` | `ReplyReason` | as above |
| `sendBack` | `bool` (getter) | `reason == ReplyReason.english` |
| `hanCount` | `int` | Han ideographs in the prose (0 for `alreadySentBack` / `unreadable`) |
| `latinCount` | `int` | ASCII letters in the prose (0 for `alreadySentBack` / `unreadable`) |

### Functions

| Function | Input → output | Rule |
| --- | --- | --- |
| `replyProse(String reply)` | reply → prose | removes code blocks, inline code, link targets, URLs and path-like tokens (research Decision 4) |
| `replyVerdict(String reply)` | reply → `ReplyVerdict` | `chinese`, `tooShort` or `english` on `replyProse(reply)` |
| `hookVerdict(String stdin)` | hook input → `ReplyVerdict` | `unreadable` / `alreadySentBack` first, then `replyVerdict(last_assistant_message)` |
| `stopHookOutput(String stdin)` | hook input → `String?` | the block JSON when `hookVerdict(stdin).sendBack`, otherwise `null`; never throws |
| `runReplyLanguage(List<String> args, String stdin, StringSink out, StringSink err)` | CLI → `int` exit code | no arguments: writes `stopHookOutput(stdin)` (if any) to `out`, returns 0; `--file <path>`: contract "Reply check CLI"; `main()` only reads stdin and calls it |

### State transitions of one turn

```mermaid
stateDiagram-v2
  [*] --> Working: prompt submitted (+ reminder line)
  Working --> Checking: assistant ends the turn (Stop hook)
  Checking --> Ended: chinese / tooShort / unreadable
  Checking --> Rewriting: english (decision block)
  Rewriting --> Checking2: assistant ends again (stop_hook_active = true)
  Checking2 --> Ended: alreadySentBack (always)
  Ended --> [*]
```

## Assertion report (`tool/assertion_report.dart`)

### Constants

| Name | Value | Source |
| --- | --- | --- |
| `baseBranch` | `'develop'` | research Decision 7 |
| `noCompareBranches` | `{'develop', 'main'}` | spec US2 scenario 6 |
| `testDirectory` | `'test/'`, `.dart` files only | research Decision 7 |
| `logFile` | `.dev/logs/assertions-latest.log` (written by `scripts/assertion_report.sh`) | FR-006 |

### `CallKind` (enum) and `CallRange` (final class)

| Field | Type | Rule |
| --- | --- | --- |
| `kind` | `CallKind` (`assertion`, `testCase`, `group`) | `assertion`: `expect`, `expectLater`, `expectAsync*`; `testCase`: `test`, `testWidgets`; `group`: `group` |
| `name` | `String` | the called name |
| `firstLine` | `int` (1-based) | line of the name |
| `lastLine` | `int` | line of the matching `)` (end of source when unbalanced), for every kind |

`scanTestSource(String source) → TestSourceScan` with
`calls: List<CallRange>` (ordered by `firstLine`) and `skipLines: Set<int>` (lines with the code token `skip`
followed by optional whitespace and `:`, not after `.`). Names are matched only outside comments and strings,
not after `.` and not inside a longer identifier (research Decisions 8 and 11).

Which lines a range reports:

| Use | Kinds | Lines |
| --- | --- | --- |
| removed / changed (old file) | `assertion` | `firstLine`..`lastLine` |
| removed / changed (old file) | `testCase` | `firstLine` only |
| skip added (new file) | `testCase`, `group` | an added line in `firstLine`..`lastLine` that is in `skipLines` |

### `DiffHunk` and `DiffFile` (final classes)

| Class | Field | Type | Rule |
| --- | --- | --- | --- |
| `DiffHunk` | `removed` | `List<(int line, String text)>` | old line numbers from `@@ -start[,count]`, counting up per `-` line |
| | `added` | `List<(int line, String text)>` | new line numbers from `+start[,count]`, counting up per `+` line |
| | `addsLines` | `bool` (getter) | `added.isNotEmpty` |
| `DiffFile` | `oldPath` | `String?` | from `--- a/<path>`; `null` for a new file (`/dev/null`) |
| | `newPath` | `String?` | from `+++ b/<path>`; `null` for a deleted file |
| | `hunks` | `List<DiffHunk>` | in order |
| | `deleted` | `bool` (getter) | `newPath == null` |

`parseUnifiedDiff(String diff) → List<DiffFile>`; lines other than headers, hunk headers and `-` / `+`
lines (for example `\ No newline at end of file`, `rename from`) are skipped.

### `AssertionChange` (final class)

| Field | Type | Rule |
| --- | --- | --- |
| `kind` | `ChangeKind` (`changed`, `removed`, `skipAdded`) | `changed` when a removed line of the range is in a hunk with `addsLines`; `removed` otherwise and for every range of a deleted file; `skipAdded` for an added skip marker |
| `call` | `CallKind` | from the range (for `skipAdded`: the innermost `testCase` or `group` range containing the line) |
| `path` | `String` | old path for `changed` / `removed`, new path for `skipAdded` |
| `fileDeleted` | `bool` | from `DiffFile.deleted` |
| `lines` | `List<(int, String)>` | `changed` / `removed`: the removed lines inside the range (old numbers); `skipAdded`: the one added line (new number); the first one is the reported line |

`findChanges(DiffFile file, {String? oldSource, String? newSource}) → List<AssertionChange>`: one
`changed` / `removed` item per old range that contains at least one removed line (needs `oldSource`), plus
one `skipAdded` item per added skip line inside a new `testCase` / `group` range (needs `newSource`; absent
for a deleted file); removed lines outside all ranges are ignored.

### Report functions

| Function | Input → output | Rule |
| --- | --- | --- |
| `formatReport(ReportOutcome outcome)` | outcome → `String` | the summary line and the item blocks of contracts/guardrails.md "Report format"; pure, so every format is unit tested |
| `runAssertionReport(List<String> args, StringSink out, StringSink err, {String? workingDirectory})` | CLI → `Future<int>` exit code | runs git in `workingDirectory` (default: the current directory), builds the `ReportOutcome`, writes `formatReport()` to `out`; 0 for every outcome, 2 for any argument; `main()` sets `exitCode` from it |

`ReportOutcome` (sealed): `OnNoCompareBranch(branch)`, `NoBaseBranch()`, `GitFailed(message)`,
`Compared(base, changes)` where `base` is the abbreviated merge-base and `changes` the `AssertionChange`
items (empty for "None").

### Report outcome

The `ReportOutcome` subclasses of "Report functions" map to the report lines of
[contracts/guardrails.md](contracts/guardrails.md) "Report format":

| `ReportOutcome` | Report |
| --- | --- |
| `OnNoCompareBranch(branch)` | `On <branch>: no feature branch to compare.` |
| `NoBaseBranch()` | `No develop branch: cannot find the starting point.` |
| `GitFailed(message)` | `git failed: <message>` |
| `Compared(base, [])` | `None changed, removed or skipped since develop (...)` |
| `Compared(base, changes)` | `<n> changed, removed or skipped since develop (...):` followed by one block per item |

The CLI always exits 0 for these outcomes (2 only for a usage error), and `scripts/check.sh` ignores the
exit code in any case.
