# Dart edit order guard and port forwarding cleanup (legacy design format)

- Date: 2026-11-25
- Branch: `010-dart-edit-order-guard`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`. Spec Kit artifacts remain authoritative for implementation. A short document, as allowed for tooling.

## Background and Goals

In 008 and 009 the assistant often sent several edits of one Dart file at once with the use ahead of the import or
definition; the post-edit analyzer then reported errors of a half-written file, about a dozen times, also after a rule
against it was agreed. Goal: make the order mechanical, keep real errors visible, make the written rule achievable, and
stop the Ports view from filling with ports of finished debug sessions.

## Requirements and Constraints

- A second edit of the same Dart file sent together with an earlier one is refused with an explanation; edits of other
  files, non-Dart files and later messages are untouched.
- "Not used yet" warnings right after an edit do not stop the assistant; errors and other warnings do; the full check
  still requires zero issues.
- The project instructions describe this rule.
- Reloading the window clears stale forwarded ports; debugging keeps working.
- Constraints: hooks must never block the session permanently; hooks load at session start; checks testable without
  Claude Code; no new packages.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Remember the last edited Dart file and the time in a state file; refuse an edit of the same file within N seconds | no transcript parsing | refuses quick legitimate follow-ups; a clock is not a message boundary; state to clean up |
| B | Look at the conversation record: refuse when the same message already contains an edit of that file | exact "sent together" boundary; no state | depends on the record's format |
| C | No guard; only rewrite the rule | nothing to build | the rule already failed after it was agreed |

**Choice**: B, because the boundary the problem is about is the message, and the record is already read by the
language hooks of 006.

For the warnings: (D) let the post-edit check accept a fixed list of "unused" warnings, or (E) accept every warning in
the post-edit check. **Choice**: D; E would hide warnings such as dead code that are real problems.

For the ports: (F) a setting that stops restoring forwarded ports, or (G) a task before debugging that removes them.
**Choice**: F; G cannot reach VS Code's list from WSL.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph claude["Claude Code hooks"]
    pre["pre-edit order check"]:::new
    post["post-edit analysis"]:::changed
  end
  subgraph tools["tool/ programs"]
    guard["edit order guard program"]:::new
  end
  record[("conversation record")]
  analyzer["dart analyze"]
  vscode["VS Code workspace settings"]:::changed
  rules["CLAUDE.md rule"]:::changed
  pre --> guard
  guard --> record
  post --> analyzer
  post --> guard
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["Assistant sends Edit / Write of a file"] --> B{"Dart file?"}
  B -- no --> RUN["Run the edit"]
  B -- yes --> C{"Record readable, call found?"}
  C -- no --> RUN
  C -- yes --> D{"Same message already edits this file?"}
  D -- yes --> X["Refuse with the rule"]
  D -- no --> RUN
  RUN --> E["Format and analyze the file"]
  E --> F{"Issues?"}
  F -- none --> OK["Continue"]
  F -- only unused-* warnings --> INFO["Continue, show them as information"]
  F -- anything else --> BLOCK["Stop: fix before the next edit"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class EditGuard {
    +checkPreEdit(hookInput) Decision
    +analyzerVerdict(output) Verdict
  }
  class ToolCallReader {
    +callsOfMessage(record, callId) List
  }
  class Decision {
    <<enumeration>>
    allow
    deny
  }
  class Verdict {
    <<enumeration>>
    clean
    informationOnly
    blocking
  }
  EditGuard ..> ToolCallReader : reads the record
  EditGuard ..> Decision
  EditGuard ..> Verdict
```

### Data and persistence

No stored data. The VS Code setting `remote.restoreForwardedPorts` is set to false in the workspace settings.

## Impact on Existing Code

- New: the guard program and its pre-edit hook wrapper; tests.
- Changed: the post-edit analysis wrapper, the Claude Code hook settings, the VS Code settings, `CLAUDE.md`.
- The app (`lib/`) and its tests do not change.

## Test Plan

- Unit tests: same-message detection on sample records (two edits of one file, two files, three edits, relative path,
  unreadable record), analyzer output classification.
- End to end: the wrapper scripts with sample input.
- Manual: a new session (refusal and information shown), a window reload (ports cleared).

## Decision Log

- 2026-11-25: option B as designed: the guard reads the `tool_use` lines at the end of the conversation record and
  compares the message id (`message.id`) and the normalised path; the current call is found by its id, or by name and
  input when the hook input has no id. Sidechain (sub-agent) lines are ignored.
- 2026-11-25: option D as designed, with the five codes `unused_import`, `unused_element`, `unused_field`,
  `unused_local_variable`, `unused_element_parameter`; the information reaches the assistant as the hook's additional
  context. The classification runs only when the analyzer reported issues (no extra time on clean files).
- 2026-11-25: option F as designed; whether VS Code honours the setting in the workspace settings is checked by hand.
