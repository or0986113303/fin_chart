# Research: English Source Text

**Feature**: `002-english-source-text` | **Date**: 2026-11-20 | **Plan**: [plan.md](plan.md)

The Technical Context had no open NEEDS CLARIFICATION items; the research below settles the design
choices the spec left to the plan.

## Inventory (develop at `9484f02`)

CJK lines in `lib/` and `test/`, classified by reading every line:

| Category | Lines | Files | Action |
| --- | --- | --- | --- |
| Comments (`//`, `///`, block) | 44 | 12 | Translate |
| Test and group names | 29 | 4 | Translate |
| Developer-only messages (`ArgumentError` in `lib/indicators/moving_average.dart`) | 2 | 1 | Translate |
| User-visible text in `lib/` (widget texts, tooltips, hints, model labels, `MarketDataException` and form error messages) | 66 | 8 | Keep, allow-list |
| Test assertions matching user-visible text (`expect(...)` lines) | 15 | 2 | Keep, allow-list |

- No line mixes user-visible text with a CJK comment.
- No test name spans several lines; every remaining CJK line in `test/` is an `expect(...)`.
- `MarketDataException` messages reach the screen through `e.toString()` in `ChartScreen` and
  `WatchlistScreen`, so they are user-visible.
- The `ArgumentError` messages are never shown: tests only check `throwsArgumentError`, not the text.

## Decision 1: Granularity of the tolerated inventory

- **Decision**: A line-level allow list, `scripts/language_allowlist.txt`. Each entry is a repository
  path and the exact content of one source line (leading and trailing whitespace trimmed). A CJK line
  passes only when its path and trimmed content match an entry.
- **Rationale**: FR-006 requires that a new CJK comment fails even in a file that contains tolerated
  text, and a new CJK user-visible string must fail too (User Story 3, scenario 3). Matching on content
  instead of line numbers keeps the list stable when unrelated lines move, while any edit to a tolerated
  line (including appending a CJK comment) removes the match and fails the check. The 81 tolerated lines
  become 78 entries (3 lines repeat verbatim in the same file), all in one file, satisfying SC-005.
- **Alternatives considered**:
  - *File-level exclusion* (the placeholder in the 001 design): rejected; a CJK comment added to
    `indicator_sheet.dart` would pass, violating FR-006.
  - *Inline markers* (for example a trailing `// lang-allow` on each tolerated line): rejected; it edits
    81 user-visible source lines, scatters the inventory over 10 files (fails SC-005), and lets anyone
    tolerate a new line by adding a marker, which is the kind of check weakening Constitution III forbids.
  - *Allow CJK inside string literals, reject it in comments*: rejected; new CJK user-visible strings
    and CJK test names (also string literals) would pass, and it needs a Dart-aware tokenizer.
  - *Line numbers instead of content*: rejected; every edit above a tolerated line would break the list.

## Decision 2: Stale entries

- **Decision**: The check fails when an allow-list entry no longer matches any line, and prints the
  stale entry.
- **Rationale**: FR-007 requires the list to only shrink and to be removable in 003. A stale entry would
  silently allow the same text to be reintroduced later; failing forces the entry to be deleted in the
  same change that removed the text, so 003 ends with an empty file that can be deleted.
- **Alternatives considered**: warn only (rejected: warnings are ignored, and the list would drift);
  ignore stale entries (rejected for the same reason).

## Decision 3: The allow list file itself

- **Decision**: `scripts/language_allowlist.txt` is excluded from the scan by its exact path. It accepts
  `#` comment lines and blank lines; entries are `path<TAB>trimmed line content`.
- **Rationale**: The file must contain the tolerated CJK text. Excluding exactly one path keeps the
  exclusion obvious; `lib/` and `test/` are removed from the exclusion list, so the scan scope grows.
- **Alternatives considered**: storing hashes of the lines (rejected: unreadable for the reviewer,
  fails SC-005); storing the list inside `check_language.sh` (rejected: mixes data and logic and makes
  the script itself contain CJK).

## Decision 4: Testing the language check

- **Decision**: New `scripts/test_check_language.sh` builds throwaway git repositories in a temporary
  directory, copies `check_language.sh`, and asserts the exit code for each scenario: clean repo, CJK
  comment in a file with tolerated text, CJK comment in a file without, new CJK string, tolerated line
  edited, stale entry, malformed entries (no tab, path outside `lib/` and `test/`, content without CJK),
  duplicate entry, excluded path: 11 cases in total (tasks.md T026). `scripts/check.sh` runs it after
  the language check. (The malformed-entry case was added after the format comparison found it missing
  here; the path, content and duplicate cases after `/speckit-analyze` findings C1 and U2.)
- **Rationale**: Constitution II (Testability First): the guard is logic, so it gets automated tests.
  The cases are exactly the acceptance scenarios of User Story 3 and SC-004. Git repositories in a temp
  directory keep the real working tree untouched. No new tools (bash, git, mktemp only).
- **Alternatives considered**: manual verification in `quickstart.md` only (rejected: the guard could
  regress silently); a bats test suite (rejected: new dependency, Constitution IV).

## Decision 5: How the translation is done

- **Decision**: Translate by hand with the Edit tool, one file at a time, in the order indicators →
  models → data → util → screens → widgets → tests (`lib/state/` and `lib/routing/` contain no CJK),
  running `scripts/check.sh` after each group. The allow list is generated only after all translations,
  from the remaining CJK lines, and every entry is reviewed as user-visible.
- **Translation rules** (from the spec's edge cases):
  - A comment that refers to Chinese UI text names it by meaning or identifier, never by the characters.
  - Full-width punctuation in comments becomes ASCII punctuation.
  - A test name that describes a Chinese label is written in English; its `expect` keeps the Chinese text.
  - Existing English comments are left alone; a mixed Chinese/English comment is rewritten as a whole.
- **Rationale**: `.dart` files may only change through Edit/Write (Constitution, Development Workflow);
  a scripted replacement is forbidden and could not keep meanings precise. Generating the list last
  guarantees it contains no comment or test name (FR-007: no more entries than the user-visible text).
- **Alternatives considered**: generating the list first and shrinking it during translation (rejected:
  it would briefly tolerate comments and test names, and the final review is the same work).

## Decision 6: Terminology

Translations follow `specs/architecture.md`. The ambiguous term for "period" depends on context:

| Chinese term (romanized meaning) | English | Note |
| --- | --- | --- |
| main chart | price pane | |
| sub-chart | sub-pane | |
| candle (K line) | candle | |
| moving average | moving average (MA / EMA) | |
| period, for an indicator | period | e.g. RSI period |
| period, for the chart timeframe | interval | e.g. 1h, 1d |
| volume | volume | |
| taker buy volume | taker buy volume | |
| Bollinger Bands, upper / middle / lower band | Bollinger Bands, upper / middle / lower band | |
| legend | legend | |
| scale / ticks | axis labels | |
| crosshair | crosshair | |
| watchlist, symbol | watchlist, symbol | |
| quote, market data | price, market data | |
| pane order | pane order | |

Test names follow the existing English style in the suite: lowercase sentences describing behavior
inside a group (for example `group('sma')` + `test('returns null where data is insufficient, ...')`).
