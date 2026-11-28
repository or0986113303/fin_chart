---

description: "Task list for 016-fix-reply-kana"
---

# Tasks: Reply-Language Hooks Let Japanese and Mostly English Text Through (bug fix)

**Input**: Design documents from `/specs/016-fix-reply-kana/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/verdict.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- `tool/reply_language.dart` and `test/tool/reply_language_test.dart` (plan.md Project Structure)
- `.dart` files are changed only with the Edit/Write tools, one Edit or Write per `.dart` file per message; a
  definition goes in before its use, in an earlier message (CLAUDE.md item 6)
- No CJK characters in any file: Japanese and Chinese samples are `\u{...}` escapes (research D6)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- A phase that adds or changes a wrapper also ends with `scripts/integration_test.sh` (emulator and
  headless Chrome); the merge hook runs it again before every merge into `develop` and `main`.
  This feature adds no wrapper (research D7).
- Three failed rounds on the same problem: stop and report to the user.

## Phase 1: Setup (Shared Infrastructure)

No setup tasks: no new package, file or folder.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: the new reasons, counts and constants that both stories use, without any rule change yet

- [X] T001 Add the escaped samples near the top of test/tool/reply_language_test.dart (research D6): the two recorded
  Japanese thinking sentences (2026-11-27 device test; 015 git hook and feature number), one kana-only Japanese
  sentence, and a test "the escaped samples hold kana and Han ideographs" that counts code points of each sample
  (at least one kana letter, at least one Han ideograph where the original had kanji)
- [X] T002 Test in a new group `verdict counts (016)` of test/tool/reply_language_test.dart: `ReplyReason.japanese` and
  `ReplyReason.mostlyEnglish` exist and `ReplyVerdict(ReplyReason.japanese).sendBack` /
  `ReplyVerdict(ReplyReason.mostlyEnglish).sendBack` are true; `kanaCount` and `functionWordCount` default to 0; for an
  existing Chinese and an existing English sample `replyVerdict()` still gives the old reason and counts; run it and
  confirm it fails to compile
- [X] T003 In tool/reply_language.dart (data-model.md `ReplyReason`, `ReplyVerdict`, constants): add
  `ReplyReason.japanese` and `.mostlyEnglish`, `ReplyVerdict.kanaCount` and `.functionWordCount` (named, default 0),
  `sendBack` for the three send-back reasons, and the constants `kanaRanges`, `englishFunctionWords` (64 words of
  research D2), `mostlyEnglishRatio = 5`, `mostlyEnglishMinWords = 3`, each with a doc comment naming its research
  decision; `replyVerdict()` unchanged. Exhaustive `switch` statements over `ReplyReason` that the analyzer reports get
  the new values with the existing English behaviour for now
- [X] T004 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Japanese messages are sent back like English ones (Priority: P1) 🎯 MVP

**Goal**: any kana letter in the prose sends a text back as Japanese, in every guard, with the cause named
(contracts/verdict.md rule 1 and the `japanese` column)

**Independent Test**: spec.md US1: the escaped Japanese samples are sent back by `replyVerdict()` and by each hook
entry point once; Traditional Chinese samples without kana pass

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**
> All in test/tool/reply_language_test.dart, one edit per message, in this order.

- [X] T005 [US1] Group `japanese (016 US1)`, verdicts: both recorded samples and the kana-only sample →
  `ReplyReason.japanese` with `kanaCount > 0`; Japanese inside backticks or a path is removed before judging (a Chinese
  sentence with a backticked Japanese word → `chinese`); a Chinese sentence whose only non-Han CJK characters are the
  ideographic comma and full stop (U+3001, U+3002), the katakana middle dot U+30FB and the prolonged sound mark U+30FC →
  `chinese` with `kanaCount == 0`; a Chinese sentence quoting one katakana word in prose → `japanese` (spec edge case);
  a Bash description with kana and fewer than 10 Latin letters → `japanese` (`minLatin: minDescriptionLetters`)
- [X] T006 [US1] Hook tests in the same group, through the existing helpers of the `hookVerdict and stopHookOutput`,
  `pre-tool (006 US1)` and `post-tool (006 US2)` groups: Stop with a Japanese final reply → block with the Japanese
  final-reply text (contracts/verdict.md "Texts"), sent back once (`stop_hook_active` passes); Stop with a Japanese
  message among other texts → `turnReason` quotes it with `[Japanese] `; post-tool with a Japanese text block and with a
  Japanese thinking block → block quoting `[Japanese] ` (after `thinking: ` for thinking), not repeated at the next
  step; pre-tool Bash with a Japanese description and AskUserQuestion with a Japanese question → deny with the cause
  sentence, the same input again passes (SC-001, SC-004); Stop with a turn whose only Japanese is a thinking block →
  passes (the Stop hook never judges thinking, spec edge case)
- [X] T007 [US1] `runReplyLanguage` test: `--file` on a Japanese file prints
  `send back (japanese): han=<n> latin=<n> kana=<n>` and returns 1 (FR-005)
- [X] T008 [US1] Run `scripts/test.sh test/tool/reply_language_test.dart` and confirm the T005–T007 tests fail
  (except the backticked-word and punctuation cases, which already pass today and stay as guards)

### Implementation for User Story 1

- [X] T009 [US1] Count kana letters in `replyVerdict()` and apply rule 1 (contracts/verdict.md) before the Han check in
  tool/reply_language.dart (data-model.md `ReplyVerdict.kanaCount`)
- [X] T010 [US1] Japanese texts in tool/reply_language.dart: the final-reply text for `japanese` used by
  `stopHookOutput()`; `stepReason()` and `turnReason()` prefix a Japanese passage with `[Japanese] ` (judging each
  passage with `replyVerdict()`); the Bash description and question deny reasons insert the Japanese cause sentence;
  English cases keep their texts exactly
- [X] T011 [US1] `runReplyLanguage()` in tool/reply_language.dart appends ` kana=<n>` for `japanese`
- [X] T012 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix
  until the analyzer reports zero issues and all tests and the language check pass; the assertion report lists no
  changed or removed assertion (SC-003)

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Mostly English messages with a few Chinese words are sent back (Priority: P2)

**Goal**: rule 4 of contracts/verdict.md in every guard, with the cause named, and no false send-back of the
legitimate patterns found by the calibration

**Independent Test**: spec.md US2: English paragraphs with one or two Chinese words are sent back; the legitimate
patterns of research.md pass

### Tests for User Story 2

> All in test/tool/reply_language_test.dart, one edit per message, in this order.

- [X] T013 [US2] Group `mostly English (016 US2)`, verdicts: at least 5 English paragraphs of 30 or more Latin letters
  with one or two Chinese words (escaped), one of them with two separate Chinese words → `mostlyEnglish` with
  `functionWordCount >= 3` (SC-005); legitimate patterns of the calibration, rewritten in English words with escaped
  Chinese → `chinese`: a Chinese sentence naming three English section titles (no function words), the Spec Kit
  "Extension Hooks" block followed by a short Chinese line (one function word), a long Chinese report quoting English
  requirement text (ratio about 4 with many function words), a Bash description of a Chinese verb with two English
  identifiers (ratio about 6, no function words)
- [X] T014 [US2] Boundary tests in the same group: ratio exactly 5 with exactly 3 function words → `mostlyEnglish`;
  ratio just under 5 → `chinese`; 2 function words → `chinese`; 29 Latin letters → `chinese`; function words counted as
  whole words ignoring case (`The`, `THE`; `there` does not count `the`, `another` does not count `the`); a Bash
  description with 10 letters, ratio 5 and 3 function words → `mostlyEnglish` (`minLatin: minDescriptionLetters`)
- [X] T015 [US2] Hook and manual tests in the same group: Stop final reply → the mostly-English final-reply text;
  `turnReason` and post-tool quote with `[mostly English] `; Bash description and question deny with the
  mostly-English cause sentence; each once only; `--file` prints
  `send back (mostlyEnglish): han=<n> latin=<n> words=<n>` and returns 1
- [X] T016 [US2] Run `scripts/test.sh test/tool/reply_language_test.dart` and confirm the T013–T015 send-back tests
  fail (the legitimate-pattern and below-threshold cases already pass today and stay as guards)

### Implementation for User Story 2

- [X] T017 [US2] Count function words in `replyVerdict()` and apply rule 4 (contracts/verdict.md) in
  tool/reply_language.dart (data-model.md `ReplyVerdict.functionWordCount`, `mostlyEnglishRatio`,
  `mostlyEnglishMinWords`)
- [X] T018 [US2] Mostly-English texts in tool/reply_language.dart: the final-reply text, the `[mostly English] `
  prefix in `stepReason()` / `turnReason()`, the cause sentence of both deny reasons
- [X] T019 [US2] `runReplyLanguage()` in tool/reply_language.dart appends ` words=<n>` for `mostlyEnglish`
- [X] T020 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix
  until the analyzer reports zero issues and all tests and the language check pass; the assertion report lists no
  changed or removed assertion (SC-003)

**Checkpoint**: All user stories work independently

---

## Phase 5: Calibration mode (FR-010, SC-006 part b)

**Purpose**: make the measurement of research.md repeatable and tested (`/speckit-analyze` C1, research D8,
contracts/verdict.md "Calibration mode")

- [X] T021 Tests in a new group `calibrate (016)` of test/tool/reply_language_test.dart: fixture transcripts written to a
  temporary directory (a Chinese text, an English text, a Japanese thinking block, a mostly English text, a Chinese and a
  mostly English Bash description, a Chinese AskUserQuestion, a sidechain line with English text that must be ignored,
  an unreadable line, and a path that does not exist); `runReplyLanguage(['--calibrate', ...])` returns 0 and prints the
  header line with the transcript and skipped-line counts, the four kind lines with the counts of each reason, and one
  location line per send-back of a text with Han ideographs (kind, reason, file name, uuid or tool_use id); no fixture
  text appears in the output; run them and confirm they fail
- [X] T022 Implement `--calibrate` in tool/reply_language.dart (reading the lines with the existing transcript helpers
  where they fit, `replyVerdict()` with the `minLatin` of each kind, the question texts joined like the pre-tool hook)
  and list it in the usage text
- [X] T023 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass
- [X] T024 SC-006 part b: run `dart tool/reply_language.dart --calibrate ~/.claude/projects/<project>/*.jsonl` on the
  owner's machine; look up each location line locally and confirm it is a true drift; replace the calibration table of
  research.md with the counts (no text copied) and record the result

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T025 [P] Update `specs/architecture.md` as listed in plan.md Design Delta: the `replyTool` node label (Japanese,
  mostly English, `--calibrate`) and a 016 entry in the "Decision Log"
- [X] T026 [P] Update `CLAUDE.md`: the four-hooks paragraph (how prose is judged: kana, English, mostly English), the
  command table row of `tool/reply_language.dart` (`--calibrate`) and the `tool/reply_language.dart` line of
  "Architecture"
- [X] T027 [P] Add 016 to the index in `specs/README.md`
- [X] T028 [P] Dual design documents: update `specs/016-fix-reply-kana/format-comparison.md` (Implementation Scope
  actual column, Effort, Verdict) and the Decision Log of legacy-design.md (the calibration mode was added after
  `/speckit-analyze`)
- [X] T029 Set the status of spec.md and legacy-design.md to Implemented, and add a `docs/SESSION_LOG.md` note
  (Done / Status / Next) on this branch
- [X] T030 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none
- **Foundational (Phase 2)**: T001 → T002 → T003 → T004 - BLOCKS both stories
- **US1 (Phase 3)**: T005 → T006 → T007 → T008 → T009 → T010 → T011 → T012
- **US2 (Phase 4)**: after US1 (same two files): T013 → T014 → T015 → T016 → T017 → T018 → T019 → T020
- **Calibration mode (Phase 5)**: after US2 (same two files; it judges with the final rules): T021 → T022 → T023 →
  T024
- **Documentation and Handoff (Phase 6)**: after T024 (its counts go into research.md); T025–T028 in any order, then
  T029, T030

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Verdict rule before the texts that depend on its reason, texts before the manual output
- Story complete (checks pass) before the next priority

### Parallel Opportunities

- T025, T026, T027 and T028 touch different files
- No parallel Dart work: every Dart task touches tool/reply_language.dart or test/tool/reply_language_test.dart

### Parallel Example: Phase 6

```text
Task: "T025 Update specs/architecture.md"
Task: "T026 Update CLAUDE.md"
Task: "T027 Add 016 to specs/README.md"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 2: Foundational
2. Phase 3: User Story 1 (the recorded bug)
3. **STOP and VALIDATE**: `scripts/check.sh` passes, report to the user
4. Phase 4: User Story 2, then Phases 5 and 6; merge into `develop` when the owner asks (the merge hook runs the
   integration tests)

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- The hooks of this very session run the code being changed: `.claude/hooks/*_language.sh` call
  `dart "$PROJECT_DIR/tool/reply_language.dart"` in place, without `scripts/install_dev_config.sh`. A mistake shows up
  at once as wrong hook feedback (a compile error makes the hooks pass silently, `|| true`); that is a supplement,
  never the verification
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
