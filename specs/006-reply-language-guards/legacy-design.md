# Reply-Language Guardrails Beyond the Final Reply, and a Lock File Report (legacy design format)

- Date: 2026-11-23
- Branch: `006-reply-language-guards`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Write this document from the spec
> on your own, without copying from `plan.md`, so `format-comparison.md` can compare the two.
> Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

The project requires everything the assistant shows the owner to be in Traditional Chinese. Feature 004
added a reminder at every prompt and a check of the final reply only. In 005 the assistant's questions
with choices, most messages between steps, the command descriptions and the visible reasoning were English
for a long stretch; the final-reply check never saw them. The same feature committed an unintended
dependency version change in the lock file that reached the stable branch.

After this change:

- an English question with choices is stopped before the owner sees it and asked again in Chinese;
- an English command description stops the command until it is described in Chinese;
- an English message between steps, or readable English reasoning, is pointed out at the next step;
- a turn with English messages anywhere is sent back once at its end;
- the full check reports lock file version changes, especially those without a manifest change.

## Requirements and Constraints

- Functional: spec US1–US4 and FR-001–FR-011 (questions stopped, descriptions stopped, messages and
  reasoning reported at the next step, whole turn judged at the end, lock report).
- Non-functional: a check on every step must stay fast on long sessions (the 005 conversation log grew to
  several megabytes); nothing may block the session for good (each text is stopped or sent back once at
  most; broken input passes).
- Constraints:
  - Same judgment as 004 (Chinese prose required once enough Latin letters remain after removing code,
    paths and identifiers), so the same text never passes one check and fails another.
  - Testable without the assistant (Constitution II): recorded inputs, throwaway repositories.
  - No new packages (Constitution IV); development tooling stays in `tool/` and `dev_config/claude/`.
  - The check result of `scripts/check.sh` must not change because of a report (like the assertion
    report).

## Options

### Where to catch English text

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Stop questions and commands before they are shown; report messages after the next step; judge the whole turn at the end | the owner never sees an English question; lapses in messages last one step | three hook entry points to maintain |
| B | Only extend the end-of-turn check to the whole turn | one change, no per-step cost | lapses last a whole turn (in 005 a turn ran for an hour); questions are already shown |
| C | Stronger instructions only (louder reminder, examples) | no code | 005 showed the reminder is ignored under load |

**Choice**: Option A. The owner's complaint was exactly that nothing stopped the lapse early; B and C
leave that open.

### How the per-step check finds new messages

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Remember how far the conversation log was read; read only the new part each step | constant cost per step | needs a small state file per session |
| B | Re-read the whole log every step and remember which messages were reported | simpler state | cost grows with the session (megabytes per step) |
| C | Read only the last message | trivial | misses messages when several were written before one step |

**Choice**: Option A.

### Where the lock report runs

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | A report at the end of `scripts/check.sh`, next to the assertion report | runs before every commit through the existing pre-commit hook; also visible in manual checks | none significant |
| B | A separate git pre-commit step | only at commit time | a second place that runs before a commit; not visible in manual checks |

**Choice**: Option A.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph claude["assistant tool environment"]
    ASK["question with choices"]
    CMD["command (with description)"]
    MSG["messages and reasoning (conversation log)"]
    END["end of turn"]
  end
  subgraph hooks["development hooks"]
    PRE["pre-step check<br/>questions, descriptions"]:::new
    POST["per-step check<br/>new messages, reasoning"]:::new
    STOP["end-of-turn check<br/>whole turn"]:::changed
    REM["prompt reminder (004)"]
  end
  subgraph tool["tool/ (Dart)"]
    JUDGE["reply-language judgment (004)"]:::changed
    LOG["conversation log reader"]:::new
    LOCK["lock file report"]:::new
  end
  STATE[(".dev/hooks per-session state")]:::new
  CHECK["scripts/check.sh"]:::changed
  ASK --> PRE
  CMD --> PRE
  MSG --> POST
  END --> STOP
  PRE --> JUDGE
  POST --> LOG
  POST --> JUDGE
  STOP --> LOG
  STOP --> JUDGE
  PRE --> STATE
  POST --> STATE
  CHECK --> LOCK
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram: before a question or command

```mermaid
flowchart TD
  A["Assistant prepares a question or a command"] --> B{"Question or command with a description?"}
  B -- no --> RUN["Show / run"]
  B -- yes --> C["Join the texts; judge (questions: 30 letters, descriptions: a lower minimum)"]
  C --> D{"English?"}
  D -- no --> RUN
  D -- yes --> E{"This exact input stopped before?"}
  E -- yes --> RUN
  E -- no --> F["Remember it; stop; tell the assistant to redo it in Chinese"]
```

### Flow diagram: after each step and at the end of the turn

```mermaid
flowchart TD
  S["Step finished"] --> R["Read the log from the remembered position"]
  R --> J["Judge new messages and readable reasoning"]
  J --> P["Remember the new position"]
  P --> Q{"Any English?"}
  Q -- yes --> T["Tell the assistant, quoting them"]
  Q -- no --> N["Nothing"]
  E["Turn ends"] --> X{"Already sent back once?"}
  X -- yes --> Z["End"]
  X -- no --> Y["Judge every message of this turn (not reasoning)"]
  Y --> W{"Any English?"}
  W -- yes --> V["Send back once with the passages"]
  W -- no --> Z
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class ReplyJudgment {
    +verdict(text, minLetters) Verdict
  }
  class Verdict {
    +reason
    +sendBack bool
  }
  class ConversationLog {
    +blocksFrom(position) List
    +currentTurn() List
  }
  class LogBlock {
    +id
    +kind text_or_reasoning
    +text
  }
  class SessionState {
    +position
    +stoppedInputs
  }
  class PreStepCheck
  class PerStepCheck
  class EndOfTurnCheck
  class LockReport {
    +versions(lockText) Map
    +changes(before, after) List
  }
  ReplyJudgment ..> Verdict : returns
  ConversationLog ..> LogBlock : yields
  PreStepCheck ..> ReplyJudgment
  PreStepCheck --> SessionState
  PerStepCheck ..> ConversationLog
  PerStepCheck ..> ReplyJudgment
  PerStepCheck --> SessionState
  EndOfTurnCheck ..> ConversationLog
  EndOfTurnCheck ..> ReplyJudgment
```

### Data and persistence

One state file per session under `.dev/` (git-ignored): the read position in the conversation log and
the inputs already stopped once. A missing or corrupt file means "start at this turn, nothing stopped
yet"; a failure to write is ignored. The lock report writes its log next to the other check logs.

## Impact on Existing Code

- `tool/reply_language.dart`: the judgment takes a minimum letter count; new hook modes for before and
  after a step; the end-of-turn mode judges the whole turn and falls back to the final reply.
- New: a conversation log reader and the lock report in `tool/`; two hook wrappers in
  `dev_config/claude/hooks/`; their entries in `dev_config/claude/settings.json`.
- `scripts/check.sh`: one report line at the end; its result is unchanged.
- `CLAUDE.md`: the hooks paragraph (messages between steps are now checked), the reasoning rule, commands
  and logs.
- The app (`lib/`) is not touched.

## Test Plan

- Unit tests: judgment with the two minimums; log reading (new part only, broken last line, sub-agent
  entries skipped, empty reasoning skipped, current turn boundaries); pre-step decisions (question,
  description, once only, broken input); per-step decisions (once per message, first run of a session);
  end-of-turn decisions (whole turn, fallback, once only); lock versions and changes.
- End to end: the lock report in throwaway git repositories (no change, with and without a manifest
  change, checksum only, no commit yet).
- By hand: one session in which the owner provokes each case.

## Open Items

- Whether the tool environment lets a check stop a question with choices like any other step (to be
  confirmed before relying on it; if not, questions fall back to the per-step report).
- This document was written by the same assistant in the same session as the Spec Kit plan, after the
  plan; it cannot be fully independent (as in 005).

## Decision Log

Where the implementation differs from this design, and why.

- The checks are functions in `tool/reply_language.dart` (`preToolOutput()`, `postToolOutput()`,
  `stopHookOutput()`), not the classes `PreStepCheck`, `PerStepCheck` and `EndOfTurnCheck`: each check is
  one decision over one JSON input, with no state of its own beyond the session file.
- `ConversationLog` became `tool/transcript.dart` with `readTranscript()`, `currentTurnStart()` and
  `currentTurnTexts()`; `LogBlock` is `AssistantBlock` (`uuid`, `kind`, `text`).
- `SessionState` is `HookState` in `.dev/hooks/<session_id>.json`: `offset` (the read position) and
  `denied` (hashes of the last 50 stopped inputs).
- The "lower minimum" for command descriptions is 10 letters (measured on the 005 transcript).
- The end-of-turn check treats transcript blocks contained in the final reply as part of it, so a turn
  where only the final reply is English keeps the 004 send-back reason; this design did not say how the
  final reply is told apart.
- The lock report has its own wrapper `scripts/lock_report.sh` (log in `.dev/logs/lock-latest.log`), like
  the assertion report.
