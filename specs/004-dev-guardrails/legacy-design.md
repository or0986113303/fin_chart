# Development Guardrails (legacy design format)

- Date: 2026-11-21
- Branch: `004-dev-guardrails`
- Status: Draft

> Transition period only (Constitution "Transition Period"). Write this document from the spec
> on your own, without copying from `plan.md`, so `format-comparison.md` can compare the two.
> Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

The review at the end of feature 003 found six lapses of the assistant: replies drifted into English in a long
English-heavy session; a test assertion was made slightly less strict without telling the owner; deleted
assertions could only be traced from memory; a "run the full check" task was satisfied by an earlier run;
edits left Dart files broken in between and the hook's analyzer errors were passed over; a temporary file was
written to the system temporary folder. The rules for most of these already existed in `CLAUDE.md`; what was
missing was a mechanism that makes a lapse visible at the moment it happens.

Goal: the owner sees Traditional Chinese replies without having to ask, sees which test checks a branch
removed or changed without having to ask, and can point to a written rule for the rest. The app is unchanged.

## Requirements and Constraints

- Functional
  - Every turn reminds the assistant of the reply language; a final reply clearly in English is sent back
    once to be rewritten. Code, commands, paths and short replies never trigger it; it can never loop.
  - The full check lists changed and removed assertions and test cases of the branch (committed and
    uncommitted), with file, line and old content; it never changes the check result.
  - `CLAUDE.md` states the three remaining rules with their reasons.
- Non-functional
  - The reply check runs at the end of every turn, so it must be fast (well under a second) and must never
    block the session when it fails.
  - The full check may become at most 2 seconds slower.
- Constraints
  - Development settings live in `dev_config/` and are installed by `scripts/install_dev_config.sh`.
  - Repository files are English; tests generate Chinese samples at run time.
  - Never weaken checks (Constitution III); no new packages without a reason (Constitution IV).

## Options

### Reply language

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Reminder only (prompt hook adds a line every turn) | Trivial, no false positives | The rule was already in context in 003 and was still missed |
| B | Reminder + deterministic end-of-turn check (Stop hook, script counts Chinese vs Latin prose, sends back once) | Catches the actual failure; testable with samples; cheap | Heuristic thresholds; the English reply is still shown before the rewrite |
| C | Reminder + model-judged end-of-turn check (prompt-type hook) | Understands mixed content | Costs a model call per turn, slower, not deterministic, hard to test |

**Choice**: Option B. It is the only option that both catches the lapse and can be unit tested.

### Assertion visibility

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | `git diff` grep for removed lines containing `expect(` | One shell line | Misses multi-line assertions; counts comments that mention `expect(` |
| B | Diff against the fork point of `develop` + scan of the old file versions for assertion and test call ranges | Catches multi-line assertions, ignores comments and strings | Needs a small scanner and diff parser |
| C | Fail the check when assertions are removed, with an approval file | Strong enforcement | Legitimate refactors need ceremony; the spec rejects failing the check |

**Choice**: Option B, implemented as a Dart tool like `tool/language_scan.dart` so it is tested by the
existing test suite.

### Remaining lapses

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Written rules in `CLAUDE.md` | No tooling; the owner can cite them | Relies on the assistant reading them |
| B | Tooling (block Bash writes to `/tmp`, refuse edits that break analysis) | Enforced | Blocking edits would make multi-step refactors impossible; Bash path detection is fragile |

**Choice**: Option A, as agreed in the spec.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph claude["Claude Code hooks (dev_config/claude)"]
    settings["settings.json"]:::changed
    remind["prompt_language_reminder.sh"]:::new
    stop["stop_reply_language.sh"]:::new
    post["post_edit_analyze.sh"]
  end
  subgraph tools["tool/"]
    reply["reply_language.dart"]:::new
    report["assertion_report.dart"]:::new
    scan["language_scan.dart"]
  end
  subgraph scripts["scripts/"]
    check["check.sh"]:::changed
    rep["assertion_report.sh"]:::new
    lang["check_language.sh"]
  end
  git[("git: develop fork point, working tree")]
  logs[(".dev/logs/assertions-latest.log")]
  settings --> remind
  settings --> stop
  settings --> post
  stop --> reply
  check --> lang --> scan
  check --> rep --> report
  report --> git
  rep --> logs
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram: end of a turn

```mermaid
flowchart TD
  A["Assistant finishes its reply"] --> B{"Already sent back in this turn?"}
  B -- yes --> Z["End the turn"]
  B -- no --> C{"Reply text available?"}
  C -- no --> Z
  C -- yes --> D["Remove code blocks, inline code, URLs, paths and identifiers"]
  D --> E{"Any Chinese character left?"}
  E -- yes --> Z
  E -- no --> F{"Enough English letters to judge?"}
  F -- no --> Z
  F -- yes --> G["Send back: rewrite the reply in Traditional Chinese"]
  G --> A
```

### Flow diagram: assertion report

```mermaid
flowchart TD
  A["check.sh runs the report"] --> B{"Current branch develop or main?"}
  B -- yes --> N1["'no feature branch to compare'"]
  B -- no --> C{"develop exists?"}
  C -- no --> N2["'cannot find the starting point'"]
  C -- yes --> D["fork point = merge-base HEAD develop"]
  D --> E["diff fork point vs working tree, test/*.dart, renames detected"]
  E --> F["for each file with removed lines: read the old version"]
  F --> G["find expect / test call ranges in the old version"]
  G --> H{"removed line inside a range?"}
  H -- no --> I["ignore"]
  H -- yes --> J{"hunk also adds lines?"}
  J -- yes --> K["changed"]
  J -- no --> L["removed"]
  K --> M["print report, save log; check result unchanged"]
  L --> M
  I --> M
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class ReplyCheck {
    +verdict(String reply) Verdict
    +hookOutput(String stdin) String?
  }
  class Verdict {
    +bool sendBack
    +String reason
  }
  class CallScanner {
    +ranges(String source) List~CallRange~
  }
  class CallRange {
    +String kind
    +int firstLine
    +int lastLine
  }
  class DiffParser {
    +parse(String diff) List~FileDiff~
  }
  class FileDiff {
    +String oldPath
    +bool deleted
    +List~Hunk~ hunks
  }
  class Report {
    +run(List~String~ args) int
  }
  ReplyCheck ..> Verdict : creates
  CallScanner ..> CallRange : creates
  DiffParser ..> FileDiff : creates
  Report ..> CallScanner : uses
  Report ..> DiffParser : uses
  FileDiff *-- Hunk
```

### Data and persistence

No settings keys. The report log `.dev/logs/assertions-latest.log` is overwritten on every run (ignored folder).

## Impact on Existing Code

- `dev_config/claude/settings.json`: two new hook entries; `.claude/` updated by the install script.
- `scripts/check.sh`: one extra step and result line; exit code formula unchanged.
- `CLAUDE.md`: three rules, the hook description, commands, logs and tree; `specs/architecture.md`:
  development checks.
- No `lib/` or existing test changes.

## Test Plan

- Unit tests: reply verdict on English, Chinese (generated), mixed, code only, path only, short, empty
  samples; hook output for already-sent-back and malformed input; call ranges (single and multi-line,
  parentheses in strings and comments, similar names); diff parsing (counts omitted, deleted file, rename).
- End-to-end: report in throwaway git repositories (changed, deleted, test case removed, file deleted, only
  added, uncommitted, rename, comment only, on develop, no develop).
- Manual: one English-only reply in a real session is rewritten once.

## Open Items

- Whether test cases of the shell test scripts should be covered.

## Decision Log

- 2026-11-21 (plan review): the owner decided that added `skip:` arguments of test cases and groups are
  reported too (previously an open item). The report flow gains a second pass over the new file versions:
  added lines with a `skip:` marker inside a test or group call are listed as "skip added".
- 2026-11-21 (implementation): the Stop wrapper finds the project from `CLAUDE_PROJECT_DIR`, or else by
  walking up to the directory that contains `scripts/_env.sh`; a fixed two levels up pointed to
  `dev_config/` when the wrapper runs from `dev_config/claude/hooks/` in the tests.
- 2026-11-21 (implementation): "changed" versus "removed" follows git's hunk alignment; a deleted test case
  next to an unrelated added line can be labeled "changed". The item is still listed with its old content.
- 2026-11-21 (implementation): the report flow above does not show the skip pass added at plan review
  (second `/speckit-analyze` round, L1); it is described in the first entry of this log.
