# Feature Specification: Reply-Language Hooks Let Japanese and Mostly English Text Through (bug fix)

**Feature Branch**: `016-fix-reply-kana`

**Created**: 2026-11-28

**Status**: Implemented

**Input**: User description: "fix reply language hooks" — the gap recorded on 2026-11-27: a message to the owner came
out in Japanese and no hook stopped it, because a text with any Han ideograph counts as Chinese, and Japanese text
contains kanji. Scope widened by the owner on 2026-11-28 (clarification Q1, option B): mostly English text with one
or two Chinese words, which passes for the same reason, is fixed too.

## Clarifications

### Session 2026-11-28

- Q: Should this fix also catch a mostly English message that contains only one or two Chinese words, or stay limited
  to Japanese? → A: Also catch it (option B): sent back when Latin letters far outnumber Han ideographs, with the
  proportion calibrated so that no recorded Traditional Chinese reply is sent back (US2, FR-008, SC-005, SC-006).
- Q (during implementation): three existing tests use two Han ideographs before a whole English sentence as a
  "Chinese reply", which US2 sends back; how to resolve the conflict with SC-003? → A: make the Chinese part of those
  three sample inputs realistic (for example 18 instead of 2 Han ideographs), assertions unchanged (SC-003 amended).

## Background

The project requires every message to the owner in Traditional Chinese (CLAUDE.md "Response Language"). Four hooks
guard this (004, 006): a reminder on every prompt, a check of questions and command descriptions before a tool runs, a
check of the messages written since the last step after every tool, and a check of the whole turn when it ends. All of
them use one judgement: the prose of a text (code, paths and identifiers removed) passes when it contains at least one
Han ideograph, and is sent back when it has none and enough Latin letters.

Japanese writes many words with the same Han ideographs (kanji), so a Japanese text passes as Chinese. It happened
in visible thinking (the calibration of research.md found all three cases in thinking blocks, none in messages): on
2026-11-27 during 014 (about the device test passing and the data-protection check), and twice in the 015 specify step
(about creating the feature branch with the git hook and checking the feature number). The owner noticed them by
reading; the post-tool hook, which judges thinking, passed them.

## Reproduction

1. Judge a Japanese sentence that mixes kanji with hiragana and katakana, for example the 2026-11-27 message ("the
   device test passed and the data-protection check works correctly", written in Japanese), with the manual command
   `dart tool/reply_language.dart --file <file>`.
2. Expected: send back. Actual: `pass (chinese)`, because the kanji count as Han ideographs.
3. The same happens in every hook: Japanese visible thinking or a Japanese message between tool calls is not reported
   after the next tool, a Japanese final reply does not send the turn back, and a Japanese question with choices or
   command description is not denied.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Japanese messages are sent back like English ones (Priority: P1)

The owner reads every message in Traditional Chinese. When a message drifts into Japanese, the hooks treat it the way
they treat an English message today: reported once after the next step, the turn sent back once, a question or command
description denied once. Traditional Chinese messages pass as before.

**Why this priority**: it is the bug; a Japanese message is as unreadable for the purpose of the rule as an English
one, and today it is never caught.

**Independent Test**: the shared judgement gets a Japanese text (kanji with kana) and sends it back; a Traditional
Chinese text without kana passes; each of the four hook entry points shows the send-back behaviour for a Japanese
input.

**Acceptance Scenarios**:

1. **Given** a final reply in Japanese (kanji with hiragana / katakana), **When** the turn ends, **Then** the turn is
   sent back once with a reason that names Japanese as the problem and asks for Traditional Chinese.
2. **Given** visible thinking or a message between tool calls in Japanese, **When** the next tool finishes, **Then**
   the hook reports it once, quoting it, as it does for English today (all recorded cases were thinking).
3. **Given** a question with choices or a command description in Japanese, **When** the tool is about to run, **Then**
   it is denied once, and the same input again passes, as for English today.
4. **Given** a Traditional Chinese text without kana (with or without code, paths, identifiers and English technical
   terms), **When** it is judged, **Then** it passes as today.
5. **Given** the manual command `dart tool/reply_language.dart --file <file>` on a Japanese text, **Then** it prints
   `send back` with a reason that says Japanese, and exits non-zero.

### User Story 2 - Mostly English messages with a few Chinese words are sent back (Priority: P2)

A message whose sentences are English but which contains one or two Chinese words (for example an English paragraph
that ends with the Chinese word for "done") passes today, because one Han ideograph is enough. The owner's decision of
2026-11-28 (clarification Q1, option B): such a message is sent back like an English one, while normal Traditional
Chinese replies, which often contain English technical terms, still pass.

**Why this priority**: the same kind of drift as US1, but no case of it has been recorded yet; US1 fixes the observed
bug first.

**Independent Test**: the shared judgement sends back an English paragraph of at least 30 Latin letters with one or two
Han ideographs, and passes every Traditional Chinese reply recorded in the project's session transcripts.

**Acceptance Scenarios**:

1. **Given** an English paragraph of at least 30 Latin letters of prose with one or two Chinese words, **When** it is
   judged by any guard, **Then** it is sent back like English, with a reason that says the prose is mostly English.
2. **Given** a Traditional Chinese reply with English technical terms in prose, **When** it is judged, **Then** it
   passes.
3. **Given** the Traditional Chinese replies recorded in the project's session transcripts, **When** each is judged,
   **Then** none is sent back.

---

### Edge Cases

- Japanese with kana only (no kanji): sent back.
- Katakana inside code, a path, an identifier or a backticked span: removed with the code before judging, so it does
  not count.
- A Traditional Chinese message that quotes one Japanese word in prose (for example a product name in katakana):
  sent back; such a word belongs in backticks (documented for the assistant).
- Full-width punctuation shared by Chinese and Japanese (the CJK symbols and punctuation block, for example the
  ideographic full stop and comma, and the katakana middle dot U+30FB): does not count as kana; only hiragana and
  katakana letters do.
- Thinking blocks: judged by the post-tool hook as today (English or Japanese thinking reported once); the Stop hook
  still never judges thinking, so a turn whose only Japanese is thinking passes the Stop hook.
- A turn already sent back, unreadable input or a missing `dart`: passes, as today (the hooks never block the session).
- A Traditional Chinese reply with many English technical terms in prose (not in backticks), for example a summary
  that names tools and options in plain words: passes, as long as Chinese carries the sentences (US2 calibration).
- A short reply (fewer than 30 Latin letters of prose) with one Chinese word: passes, as today for short English.
- A mostly English message with exactly one Han ideograph that is a proper noun or quoted UI text: sent back; the
  assistant writes such quotes in backticks when the sentence is Chinese.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The shared judgement MUST send back prose that contains hiragana or katakana letters, whether or not it
  also contains Han ideographs.
- **FR-002**: Prose with Han ideographs and no kana MUST pass as today; English prose without Han ideographs MUST be
  judged as today (send back from 30 Latin letters, 10 for a command description).
- **FR-003**: All four guards (pre-tool question and description check, post-tool message and thinking check, Stop
  turn check, and the manual `--file` command) MUST use the changed judgement, with their existing once-only and
  never-block behaviour unchanged.
- **FR-004**: The send-back and report texts MUST say when the problem is Japanese or mostly English prose (not plain
  "English"), and still ask for Traditional Chinese with code, commands, paths and identifiers kept.
- **FR-005**: The manual command MUST print the new reason by name and exit non-zero for a Japanese text.
- **FR-006**: Every acceptance scenario and edge case MUST be verified by an automated test (Constitution II); the
  Japanese samples in tests and documents are written without CJK characters (Unicode escapes in tests, descriptions in
  documents), because the language check rejects CJK outside the text resource.
- **FR-007**: The language check of repository files (`scripts/check_language.sh`) MUST NOT change.
- **FR-008**: Prose with at least 30 Latin letters (10 for a command description) whose Han ideographs are few compared
  with its Latin letters and which reads as English sentences (common English function words, not only English names)
  MUST be sent back as mostly English. The rule is a single fixed rule (a proportion and a minimum number of English
  function words), chosen in planning and recorded with its measurements, such that the samples of SC-005 are sent back
  and the replies of SC-006 pass.
- **FR-010**: The tool MUST offer a calibration mode that judges every assistant text, thinking block and tool text
  (Bash description, question) of the transcripts it is given and prints counts per reason and kind, plus the location
  (transcript file name and block id) of every send-back of a text that contains Han ideographs, never any text, so the
  rules can be measured again on the owner's machine after any change and each such send-back can be looked up
  locally (SC-006).
- **FR-009**: The verdict MUST tell the three send-back causes apart (English, Japanese, mostly English) in the hook
  texts and in the manual command's output.

### Key Entities *(include if feature involves data)*

- **Verdict**: the result of judging one text: pass (Chinese, too short) or send back (English, and now Japanese or
  mostly English), with the counts it was based on (Han ideographs, kana letters, Latin letters).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Both recorded Japanese sentences (originally visible thinking, written as escapes in the tests) are sent
  back by every guard they are given to: 2 of 2 samples, 4 of 4 entry points.
- **SC-002**: Every Traditional Chinese reply sample already in the tests still passes (0 new false send-backs).
- **SC-003**: The existing tests of the reply-language tool pass unchanged, apart from tests added for this fix and
  three sample inputs of 004 / 006 whose "Chinese" was two Han ideographs before a whole English sentence: by US2 such
  a text is mostly English, so their Chinese part was made realistic (assertions unchanged; owner's approval of
  2026-11-28, see Clarifications).
- **SC-004**: A Japanese message is reported or sent back at most once per text, as English messages are today.
- **SC-005**: English paragraphs of 30 or more Latin letters with one or two Chinese words are sent back: every such
  sample in the tests (at least 5, including one with two separate Chinese words).
- **SC-006**: No false send-back of Traditional Chinese text, in two automated parts: (a) every legitimate pattern the
  calibration found (listed in research.md) has a test in `scripts/check.sh` that passes; (b) the calibration mode
  (FR-010), itself tested on fixture transcripts, reports 0 send-backs among the owner's recorded Chinese texts (every
  local transcript, except texts sent back as true drift), run on the owner's machine after implementation with the
  counts recorded in research.md.

## Assumptions

- Kana are the reliable sign of Japanese: Traditional Chinese prose never uses hiragana or katakana letters, so the
  fix has no false send-backs for normal Chinese replies.
- The proportion for "mostly English" (FR-008) is calibrated against the owner's own recorded transcripts on this
  machine; they are read locally during planning and never copied into the repository (only counts and the chosen rule
  are recorded). Texts that were sent back by the hooks before are excluded from the "Chinese replies" set.
- Telling Simplified from Traditional Chinese is out of scope: many characters are shared, and no misjudged Simplified
  message has been recorded.
- The hooks stay advisory and once-only; nothing about when they run changes.
- Branch, then merge into `develop` as usual; the merge hook runs the integration tests (014), which this fix does not
  touch.
