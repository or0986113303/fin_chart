# English Source Text (legacy design format)

- Date: 2026-11-20
- Branch: `002-english-source-text`
- Status: Confirmed pending (written for the format comparison)

> Transition period only (Constitution "Transition Period"). Written from `spec.md` following the
> legacy template. Spec Kit artifacts remain authoritative for implementation.
> Independence note: the same author wrote `plan.md` first, so this document cannot be fully
> independent; it was written from the spec and the source inventory, and its options were derived
> again from the legacy template's questions rather than copied from `research.md`.

## Background and Goals

Feature 001 made every repository file English except `lib/` and `test/`, which still contain Chinese
comments, test names and user-visible strings. Readers of the code and of test reports (the owner,
Claude Code) should see English everywhere except in the UI, and the language check should stop new
Chinese text from entering the code. The UI keeps its Chinese text until feature 003 introduces
localization.

## Requirements and Constraints

- Functional: translate comments, test names and developer-only messages; leave user-visible text
  unchanged; scan `lib/` and `test/` in the language check; tolerate only the current user-visible
  Chinese text.
- Non-functional: no change in app behavior (117 tests still pass, analyzer clean); the check stays fast.
- Constraints:
  - `.dart` files are changed with Edit/Write only (9p mount, analyzer and hooks).
  - Constitution III: the check must not be weakened; any tolerance has to be narrow and visible.
  - No new packages.

## Options

### What to do with the user-visible Chinese text now

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Leave the strings in place; tolerate them in the check until 003 | Smallest change; no behavior risk; 003 does the UI work once | The check needs a tolerance mechanism for about 80 lines |
| B | Move all user-visible strings into one Dart constants file now, exclude that file | Check stays a simple path exclusion; 003 starts from one file | Touches every screen and widget twice (now and in 003); a constants file is not the ARB format 003 will use, so the move is thrown away |
| C | Translate the UI to English now | No tolerance needed | Changes what users see, contradicts the spec (FR-004) and decision D11 (zh-Hant default) |

**Choice**: Option A.

### How to tolerate the remaining text

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A1 | Exclude the files that contain UI text | One line per file in the script | Comments in those files are not checked; `indicator_sheet.dart`, `watchlist_screen.dart` and `candle_chart.dart` would be unguarded |
| A2 | List each tolerated line (path + line text) in a file the check reads | Every other line is checked; editing a tolerated line breaks the match; reviewable in one place | About 80 entries to generate and review; entries must be removed when lines change |
| A3 | Mark tolerated lines with a trailing marker comment | No separate file | Changes about 80 source lines; anyone can add a marker; inventory scattered |

**Choice**: A2, with entries that no longer match failing the check so the list cannot outlive its text.

## Design

### Component diagram

Mark new components with `:::new` and changed ones with `:::changed`.

```mermaid
flowchart TB
  subgraph tooling["scripts"]
    CHK["check.sh"]:::changed
    LANG["check_language.sh<br/>scans lib/ and test/ too"]:::changed
    ALLOW["language_allowlist.txt<br/>path + line"]:::new
    TEST["test_check_language.sh"]:::new
  end
  subgraph hooks["dev_config/git/hooks"]
    PRE["pre-commit"]
  end
  subgraph code["lib/ and test/"]
    SRC["18 files<br/>comments, test names, dev messages translated"]:::changed
  end
  PRE --> CHK
  CHK --> LANG
  CHK --> TEST
  LANG --> ALLOW
  LANG --> SRC
  TEST --> LANG
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["check_language.sh"] --> B["git grep CJK lines<br/>(tracked + untracked, not excluded)"]
  B --> C{"Next line?"}
  C -- no --> S{"Every allow list entry matched?"}
  C -- yes --> D{"path + trimmed line<br/>in allow list?"}
  D -- yes --> E["Mark entry as matched"] --> C
  D -- no --> F["Record as violation"] --> C
  S -- no --> G["Record stale entries"]
  S -- yes --> H{"Any violations?"}
  G --> H
  H -- yes --> X["Print, exit 1"]
  H -- no --> OK["Print summary, exit 0"]
```

Translation order (one file at a time, `scripts/check.sh` after each group):

```mermaid
flowchart LR
  I["indicators"] --> M["models"] --> D["data"] --> U["util"] --> ST["state"] --> SC["screens"] --> W["widgets"] --> T["tests"] --> L["generate + review allow list"] --> C["enable lib/ and test/ in the scan"]
```

### Class diagram (inheritance and dependencies)

Not applicable: no Dart class, member or signature changes; the only changed "units" are shell scripts,
shown in the component diagram.

### Data and persistence

No app settings change. New file `scripts/language_allowlist.txt`: one entry per tolerated line,
`path<TAB>trimmed line`; `#` comments and blank lines ignored.

## Impact on Existing Code

- `lib/`: 11 files with comments, one of them (`indicators/moving_average.dart`) also with two
  `ArgumentError` messages; no code changes.
- `test/`: 4 files with test names, one (`indicators/moving_average_test.dart`) also with comments.
- `scripts/check_language.sh`, `scripts/check.sh`; new `scripts/language_allowlist.txt`,
  `scripts/test_check_language.sh`.
- `CLAUDE.md`: language check scope.
- Stored data: no compatibility impact.

## Test Plan

- Unit tests: unchanged app tests (117) must pass with translated names; none added or removed.
- Language check tests (`scripts/test_check_language.sh`): clean, CJK comment in a file with tolerated
  text, CJK comment in a file without, new CJK string, edited tolerated line, stale entry, malformed entry.
- Manual: read the allow list and confirm each entry is user-visible.

## Open Items

- None for this feature. Feature 003 empties and deletes the allow list.

## Decision Log

- 2026-11-20: written after `plan.md` for the format comparison.
