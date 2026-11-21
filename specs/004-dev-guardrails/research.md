# Research: Development Guardrails

Feature: `specs/004-dev-guardrails/` | Plan: [plan.md](plan.md)

The spec has no clarification markers; this document records the technical decisions behind the plan.
Hook behavior was checked against the Claude Code hooks reference (https://code.claude.com/docs/en/hooks)
for the installed version 2.1.325.

## Decision 1: Hook events for the reply language

- **Decision**: a `UserPromptSubmit` command hook prints one line on stdout with exit code 0, which Claude
  Code adds to the context of the turn (FR-001). A `Stop` command hook reads the hook input on stdin and uses
  its `last_assistant_message` (the text of the final reply) and `stop_hook_active` (true when the turn is
  already continuing because of a stop hook). To send the turn back it prints
  `{"decision": "block", "reason": "<instruction>"}` with exit code 0; Claude receives the reason and
  continues (FR-002).
- **Rationale**: both are documented settings-level hooks. A settings-level `Stop` hook runs only for the
  main agent; sub-agents fire `SubagentStop`, which is not configured, so their reports are not checked (spec
  edge case). `last_assistant_message` avoids reading the transcript, which the reference says is written
  asynchronously and may lag behind the just-finished turn.
- **Alternatives considered**: reading `transcript_path` (lags; format is internal); a `prompt` type hook
  that asks a model to judge the language (cost and latency on every turn, not deterministic, not unit
  testable); only the reminder without a check (did not prevent the 003 lapse, which happened despite the
  rule being in `CLAUDE.md`).

## Decision 2: Implementation language of the hook logic and the report

- **Decision**: Dart programs in `tool/` (`reply_language.dart`, `assertion_report.dart`), called by thin
  Bash wrappers.
- **Rationale**: `tool/language_scan.dart` set the precedent: the logic is analyzed by the project's analyzer
  rules and tested by `flutter test` in `test/tool/`, so no second test runner or language is added.
  `dart tool/language_scan.dart` starts in about 0.2 s here, fast enough for a hook that runs every turn.
- **Alternatives considered**: Python like `session_end.py` (starts faster, but would need its own test
  runner wired into `check.sh`); pure Bash with `grep -P` (the prose extraction and the parenthesis matching
  are not reasonably testable in Bash).

## Decision 3: What counts as Chinese in a reply

- **Decision**: a Han ideograph: U+3400–U+4DBF, U+4E00–U+9FFF, U+F900–U+FAFF. CJK punctuation and
  full-width forms do not count.
- **Rationale**: the question is whether the reply has Chinese prose; a full-width colon or bracket alone is
  not prose. Traditional and Simplified Chinese are not distinguished: telling them apart reliably needs a
  character table, and a reply drifting into Simplified Chinese has not happened. The ranges are a subset of
  `cjkRanges` in `language_scan.dart`; the reply tool defines its own constant instead of importing the
  scanner, so the two checks can change independently.
- **Alternatives considered**: reusing `isCjk()` (counts punctuation); detecting Traditional Chinese
  specifically (out of proportion to the risk).

## Decision 4: Prose extraction and the minimum amount of prose

- **Decision**: before counting, remove in this order: fenced code blocks (```` ``` ```` or `~~~` up to the
  closing fence or the end), inline code spans (matching backtick runs), Markdown link targets `](...)`,
  URLs (`scheme://...`), and whitespace-separated tokens that look like paths or identifiers (they contain
  `/`, `\`, `_`, `=`, `@`, `::`, or a dot between two word characters, such as `spec.md` or `a.b`). Then count
  Han ideographs and ASCII letters. The minimum is **30 Latin letters** (`minLatinLetters`).
- **Rationale**: the check must judge prose, not the English code, paths and identifiers that every reply
  contains (FR-002, acceptance scenario 3). Thirty letters is about five English words: an acknowledgement
  such as "Done." or "Committed (30b7f5b)." passes, while any English sentence of real content and the
  English "Extension Hooks" block of a Spec Kit skill (about 90 letters) are judged. The unit tests hold the
  sample set (SC-001) and pin the boundary at 29 and 30 letters.
- **Alternatives considered**: a ratio of Chinese to Latin letters (a Chinese reply that quotes a long
  English error would fail); a word-list language detector (a dependency or a large table, for a binary
  decision that "any Han ideograph" already answers).

## Decision 5: Never sending a turn back twice

- **Decision**: when `stop_hook_active` is `true`, the verdict is pass with reason `alreadySentBack`,
  whatever the reply contains (FR-003, acceptance scenario 5).
- **Rationale**: the flag is set exactly when the turn continues because of a stop hook; this project has no
  other stop hook, so it means "this turn was already sent back". Claude Code additionally overrides a stop
  hook after eight consecutive blocks, a second safety net that the design does not rely on.
- **Alternatives considered**: a marker file per session in `.dev/session/` (state to clean up, and a crash
  could leave it behind).

## Decision 6: Failure policy of the hooks

- **Decision**: every failure passes. The Dart program prints nothing when stdin is not a JSON object,
  `last_assistant_message` is missing, not a string or empty, or anything throws. The wrapper exits 0 when
  `dart` is not found and ignores the program's exit code, so the session is never blocked by the hook
  (FR-003, spec edge case "cannot be read"). The reminder hook only prints a fixed line.
- **Rationale**: a guardrail that can lock the session is worse than a missed check.
- **Alternatives considered**: exit code 2 with stderr to send back (equivalent for the assistant, but an
  error of the program itself would then also block the turn).

## Decision 7: Starting point and scope of the assertion report

- **Decision**: the starting point is `git merge-base HEAD develop`. The diff is
  `git diff -M --unified=0 --no-color --no-ext-diff <base> -- test/` against the working tree, so committed
  and uncommitted changes of tracked files are included (FR-005, acceptance scenario 4); only `.dart` files are
  considered; added skip markers come from the same diff (Decision 11). On `develop` or `main` the report says there is no feature branch to compare; without a
  `develop` branch it says the starting point cannot be found (FR-007). Any git failure is reported as one line.
  A detached `HEAD` (for example during a rebase or a bisect) is treated like a feature branch and compared
  with the merge-base of `develop`, because it is never `develop` or `main` by name.
- **Rationale**: feature branches are created from `develop` (project workflow), so the merge-base is where
  the branch started even after `develop` moved on. Untracked new test files can only add assertions, which
  are not reported. `-M` keeps a rename without content changes out of the report (spec edge case).
- **Alternatives considered**: comparing with `develop` itself (would report changes made on `develop` after
  the fork as if the branch removed them); comparing only committed changes (`HEAD`; misses the state the
  pre-commit hook actually checks).

## Decision 8: Finding assertions and test cases

- **Decision**: in the **old** version of each changed file (`git show <base>:<old path>`), a scanner finds
  calls whose name is `expect`, `expectLater` or starts with `expectAsync` (assertions), or is `test` or
  `testWidgets` (test cases), when the name is not part of a longer identifier and not preceded by `.`. An
  assertion covers the lines from its name to its matching closing parenthesis; a test case covers the line
  of its name only (its body lines belong to its assertions or are not reported). The scanner skips comments,
  string literals (single, double, triple quoted, raw) and treats `${ }` content as part of the string, so
  parentheses in strings do not break the matching. A removed line is reported when it lies in a range.
- **Rationale**: "assertion" and "test case" as defined in the spec assumptions. Ranges from the old file
  make a change to one line of a multi-line `expect` visible (spec edge case) and ignore changed comments and
  variables (spec edge case). The scanner does not need to parse Dart; balanced parentheses outside comments
  and strings are enough.
- **Alternatives considered**: matching only removed lines that contain `expect(` (misses the multi-line
  case); the `analyzer` package (a new dependency, Constitution IV, for a task the scanner covers).

## Decision 9: Changed or removed

- **Decision**: a touched range is `changed` when one of its removed lines is in a hunk that also adds lines,
  and `removed` otherwise; all ranges of a deleted file are `removed` and the file is marked as deleted. Each
  item prints its kind, the file and first old line number, and every removed line of the range with its old
  line number and content. The summary line counts the items.
- **Rationale**: with `--unified=0`, a replaced line is a hunk with both removals and additions; a deletion is
  a hunk with removals only. The owner reads the old content and judges whether the check became weaker
  (spec assumption: the report does not judge).
- **Alternatives considered**: pairing old and new lines to show a before/after (`git diff` already shows the
  new side; pairing heuristics would add little).

## Decision 10: Integration into the full check and testing

- **Decision**: `scripts/check.sh` runs `scripts/assertion_report.sh` after the other checks, prints the
  report, and adds a result line `assertions: report only (<summary>) -> .dev/logs/assertions-latest.log`; its
  exit code is not part of the result (FR-006). The pre-commit and pre-merge-commit hooks get the report
  through `check.sh`. Tests: unit tests of the scanner and the diff parser, plus end-to-end tests of
  `runAssertionReport()` in throwaway git repositories in the system temporary folder (FR-008), in
  `test/tool/assertion_report_test.dart`; the hook wrappers are run by `test/tool/reply_language_test.dart`.
- **Rationale**: one place for all tests (`flutter test`), no second Bash test suite like
  `test_check_language.sh`. Throwaway fixtures created and deleted by tests are not the "temporary files" of
  the US3 rule, which is about files the assistant writes by hand.
- **Alternatives considered**: a Bash test suite `scripts/test_assertion_report.sh` (another runner and log);
  failing the check on removed assertions (rejected in the spec: legitimate refactors remove assertions).

## Decision 11: Added skip markers

- **Decision**: in the **new** version of each changed file (the working tree file at the new path), the
  scanner also records the full range of every `test`, `testWidgets` and `group` call (name to matching
  closing parenthesis) and every line where the identifier `skip` followed by optional whitespace and `:`
  appears in code (outside comments and strings, not after `.`). An added line (from the `+` side of a hunk,
  numbered from `+start[,count]`) that is a skip line inside such a range is reported as `skip added`, with
  its new line number and content. Changing `skip: false` to `skip: true` is reported this way too (the
  added line carries the marker; the removed line lies in no assertion range).
- **Rationale**: the owner asked for it during plan review: `skip:` turns a test off without removing an
  assertion, which Constitution III names explicitly ("delete or skip failing tests"). The same scanner pass
  already tracks code, comments and strings, so the cost is one more token rule. A test or group of a new,
  untracked file is not in the diff; a new test that is skipped from the start weakens nothing that existed.
- **Alternatives considered**: matching added lines that contain `skip:` as text (reports comments and
  descriptions such as `'skip: true is ignored'`); reporting `markTestSkipped(` calls too (not used in this
  project; can be added to the name list later).

## Known limitations (accepted)

- `changed` versus `removed` follows git's hunk alignment: a deleted assertion next to an unrelated added
  line can land in the same hunk and is then reported as `changed` (found during implementation, T012: git
  paired a deleted test case with an assertion added two lines above it). The item is still listed with its
  old content; only the label differs.

- A new `return` before an assertion or a weaker matcher on an added line weakens a test without a removed
  assertion line; the report shows the evidence it can find, and the owner reviews the rest in the diff.
- Test cases in shell test scripts (`run_case` in `scripts/test_check_language.sh`) are not covered; the spec
  defines assertions as the test framework's `expect` family.
- Messages between tool calls are covered only by the reminder (spec assumption).
