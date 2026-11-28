# Reply-Language Hooks Let Japanese and Mostly English Text Through (legacy design format)

- Date: 2026-11-28
- Branch: `016-fix-reply-kana`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec, without copying from
> `plan.md`. Spec Kit artifacts remain authoritative for implementation. Short, as allowed for a bug fix.

## Background and Goals

The hooks that keep the assistant's messages in Traditional Chinese accept any text with a Chinese character. Japanese
uses Chinese characters too, so Japanese messages passed twice; an English paragraph with one Chinese word passes for
the same reason. Goal: both are sent back like English; real Traditional Chinese replies, which are full of English
tool names, still pass.

## Requirements and Constraints

- Japanese (any kana) and mostly English text are sent back by all four guards, once, with the cause named.
- No false send-back of the owner's real Chinese replies; English cases behave exactly as today.
- No CJK characters in repository files: samples as escapes. No new package. Hooks never block the session.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Japanese: any kana letter. Mostly English: a ratio of English letters to Chinese characters, plus a minimum number of common English words | both signals are cheap, explainable and testable; English words separate "Chinese naming English tools" from "English sentences" | thresholds need data; a fixed word list |
| B | Japanese: kana share among East Asian characters. Mostly English: ratio only | one number per rule | short Japanese slips under a share; ratio alone cannot separate short Chinese lines full of English names from English sentences |
| C | A language-detection library | handles many languages | a dependency for a single-file tool (Constitution IV); opaque decisions; hard to test boundaries |
| D | Judge per sentence: send back when English sentences outweigh Chinese ones | close to how a reader judges | sentence splitting over mixed punctuation, code and lists is fragile |

**Choice**: Option A, with thresholds set from the owner's own transcripts so that every recorded drift is caught and
no recorded Chinese reply is.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph hooks["Claude Code hooks (unchanged wiring)"]
    pre["PreToolUse: question / Bash description"]
    post["PostToolUse: messages and thinking since the last step"]
    stop["Stop: whole turn"]
  end
  subgraph tool["tool/reply_language.dart"]
    verdict["verdict: prose counts → reason"]:::changed
    texts["deny / report / send-back texts"]:::changed
    manual["--file manual command"]:::changed
  end
  pre --> verdict
  post --> verdict
  stop --> verdict
  manual --> verdict
  verdict --> texts
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  P["prose (code, paths, identifiers removed)"] --> K{"any kana letter?"}
  K -- yes --> J["send back: Japanese"]
  K -- no --> H{"any Chinese character?"}
  H -- no --> L{"enough English letters?"}
  L -- no --> S["pass: too short"]
  L -- yes --> E["send back: English (as today)"]
  H -- yes --> M{"enough letters, letters far above characters,<br/>and several common English words?"}
  M -- yes --> ME["send back: mostly English"]
  M -- no --> C["pass: Chinese"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class ReplyReason {
    <<enumeration>>
    chinese
    tooShort
    english
    japanese
    mostlyEnglish
    alreadySentBack
    unreadable
  }
  class ReplyVerdict {
    +ReplyReason reason
    +int hanCount
    +int latinCount
    +int kanaCount
    +int functionWordCount
    +bool sendBack
  }
  ReplyVerdict --> ReplyReason
```

### Data and persistence

None; the once-only state of the hooks keeps its format.

## Impact on Existing Code

- `tool/reply_language.dart`: verdict, reason texts, manual output.
- `test/tool/reply_language_test.dart`: new cases with escaped samples; existing cases untouched.
- Documents: `specs/architecture.md`, `CLAUDE.md`, `specs/README.md`.

## Test Plan

- Unit tests: both recorded Japanese sentences, kana only, kana in code, punctuation only; English paragraphs with one
  or two Chinese words; Chinese replies naming English tools, the Spec Kit hooks block, a long Chinese report quoting
  English; the thresholds' boundaries.
- Hook flows: each guard with a Japanese and a mostly English input, sent back once, the cause named; English inputs
  get today's texts.
- Calibration: on the local transcripts, before the thresholds are fixed (counts recorded, text not copied).

## Open Items

- None.

## Decision Log

Where the implementation differs from this design, and why.

- `--calibrate` (not in this design): added after `/speckit-analyze` found that the measurement rested on a throwaway
  script (Constitution II); it reuses the transcript reader and prints counts and block ids only.
- Three existing test inputs of 004 / 006 were given realistic Chinese (owner-approved): with two Han ideographs
  before a whole English sentence they are mostly English by this design's own rule.
- Status set to Implemented.
