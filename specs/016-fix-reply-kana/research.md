# Research: Reply-Language Hooks Let Japanese and Mostly English Text Through

**Feature**: `016-fix-reply-kana` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)

## Calibration (SC-006, FR-008)

Measured on 2026-11-28 (before implementation; to be repeated with the calibration mode of D8) with a throwaway script
in the session scratchpad that imports `tool/reply_language.dart`
(`replyProse()`) and `tool/transcript.dart` (`readTranscript()`) and reads every local transcript of the project
(`~/.claude/projects/<project>/*.jsonl`, 15 files, 94 MB). Only counts are recorded here; no transcript text is copied
into the repository (spec Assumptions).

| Set | Blocks | With Han | With kana |
| --- | --- | --- | --- |
| assistant text blocks (non-sidechain) | 1 733 | 1 507 | 0 |
| assistant thinking blocks (non-sidechain) | 478 | 451 | 3 |
| Bash descriptions and AskUserQuestion texts | 3 240 | 2 002 | 0 |

Findings:

- The two recorded Japanese drifts (and a third of the same kind) are **thinking** blocks, not text blocks: the
  post-tool hook judges thinking, and passed them because they contain kanji. All 3 blocks with kana are Japanese
  drift; no Chinese block contains kana (0 false positives for D1).
- Two text blocks are mostly English drift that passed because of a few Han ideographs: an English summary of 1 562
  Latin letters with 10 Han ideographs (a quoted Chinese term), and an English sentence of 56 letters with one quoted
  four-character Chinese pane name. They are excluded from the "Chinese replies" set of SC-006 as true positives.
- Latin letters per Han ideograph alone does not separate the sets: legitimate Chinese texts reach 9.1 (the Spec Kit
  "Extension Hooks" block that the skills require, followed by a short Chinese line) and 8.8 (a short Chinese sentence
  naming three English section titles); the smaller drift is at 14.0. Bash descriptions reach 5.8 with no English
  sentence at all (a Chinese verb with two English identifiers).
- English function words (D2 list) separate them: legitimate texts with a latin/han ratio of at least 5 have at most
  1 function word (the hooks block: "To execute"); legitimate texts with 3 or more function words have a ratio of at
  most 4.1 (a long Chinese analysis report quoting English requirement text). No Bash description or question with Han
  ideographs has 2 or more function words. The two drifts have 6 and 115.

Result for the rule of D2 on the whole set: sent back = the 2 drifts; false send-backs = 0 of 1 505 Chinese text
blocks, 0 of 448 Chinese thinking blocks, 0 of 2 002 tool texts with Han.

## Result with the calibration mode (T024, SC-006 part b)

Run on 2026-11-28 after implementation: `dart tool/reply_language.dart --calibrate` on the 15 local transcripts (the
same files as above, now including this session), with the implemented `replyVerdict()`. Counts only:

| Kind | chinese | tooShort | english | japanese | mostlyEnglish |
| --- | --- | --- | --- | --- | --- |
| text | 1 557 | 47 | 184 | 0 | 2 |
| thinking | 473 | 0 | 27 | 5 | 0 |
| description | 1 951 | 17 | 1 199 | 0 | 0 |
| question | 24 | 0 | 3 | 0 | 0 |

Send-backs of texts with Han ideographs (located by file and id, looked up locally): the 2 `text mostlyEnglish` are the
two English drifts found before (an English summary and an English sentence with one quoted Chinese pane name); the 5
`thinking japanese` are the 3 recorded drifts plus 2 drifts of this session that the new rule reported live during
implementation (kana never occur in Chinese, so every kana block is Japanese by definition). False send-backs: 0.

## D1: What counts as Japanese

- **Decision**: prose with at least one kana letter is Japanese and sent back, before any other rule and regardless of
  Han ideographs or length. Kana letters: hiragana U+3041–U+3096, katakana U+30A1–U+30FA, katakana phonetic extensions
  U+31F0–U+31FF. Not counted: the iteration and voicing marks (U+3099–U+309F, U+30FB–U+30FF, including the middle dot
  U+30FB and the prolonged sound mark U+30FC) and the CJK symbols and punctuation block (U+3000–U+303F), so shared
  full-width punctuation never makes a Chinese text Japanese.
- **Rationale**: Traditional Chinese prose never uses kana letters (0 of 1 956 Chinese blocks and 2 002 tool texts);
  every Japanese sentence has them (3 of 3 drifts, 21–45 kana each). One letter is enough, so short Japanese
  descriptions are caught as well (FR-001, spec edge case "kana only").
- **Alternatives considered**: a share of kana among CJK characters (no case needs it; a threshold would let short
  Japanese through); counting the marks (U+30FC appears in no Chinese text either, but the letters alone suffice and the
  narrower set matches the spec's edge case).

## D2: What counts as mostly English

- **Decision**: prose without kana, with Han ideographs, is mostly English when all three hold: Latin letters at least
  the guard's minimum (30, or 10 for a command description: the existing `minLatin`), Latin letters at least
  `5 ×` Han ideographs, and at least 3 English function words. Function words are counted as whole ASCII words of the
  prose, ignoring case, from this fixed list (64 words): a, all, also, an, and, are, as, at, be, been, but, by, can,
  could, did, do, does, for, from, had, has, have, he, here, how, i, if, in, into, is, it, its, next, no, not, now, of,
  on, or, she, should, so, than, that, the, then, there, these, they, this, those, to, was, we, were, what, when, which,
  who, why, will, with, would, you.
- **Rationale**: the calibration above: ratio 5 sits between 4.1 (highest legitimate ratio with 3 or more function
  words) and 14.0 (lowest drift); 3 function words sit between 1 (highest legitimate count at ratio 5 or more) and 6
  (lowest drift). An English sentence of 30 letters normally has 3 function words; a Chinese sentence that only names
  English tools, files or section titles has none. The rule is one fixed predicate (FR-008), no per-guard tuning.
- **Alternatives considered**: ratio only (no threshold separates 9.1 legitimate from 14.0 drift with a margin, and
  Bash descriptions reach 5.8); function words only (a long Chinese report quoting English text has 140); a share of
  English "sentences" by punctuation (Chinese and English punctuation mix freely in replies, harder to explain and to
  test); a language-detection package (Constitution IV, and the tool must stay a single-file script without
  dependencies).

## D3: Verdict reasons and precedence

- **Decision**: `ReplyReason` gains `japanese` and `mostlyEnglish`; `sendBack` is true for `english`, `japanese` and
  `mostlyEnglish`. Order: kana → `japanese`; no Han → `tooShort` or `english` as today; mostly English (D2) →
  `mostlyEnglish`; otherwise `chinese`. `ReplyVerdict` gains `kanaCount` and `functionWordCount` (default 0).
- **Rationale**: existing reasons and counts stay exactly as they are, so every existing test passes unchanged
  (SC-003); the two new causes are distinguishable (FR-009).
- **Alternatives considered**: reusing `english` for both new causes (FR-004 / FR-009 require naming them).

## D4: Texts the guards send

- **Decision**: unchanged for `english`. For the new causes:
  - Stop hook, final reply only: `sendBackReason` stays for `english`; `japanese` gets "The final reply is in Japanese
    (it contains kana)…" and `mostlyEnglish` "The final reply is mostly English with only a few Chinese words…", both
    ending with the same instruction as `sendBackReason`.
  - Per-step and end-of-turn reasons: each quoted passage of a new cause is prefixed with `[Japanese]` or
    `[mostly English]`; English passages are quoted as today.
  - Bash description and question deny reasons: one sentence naming the cause is added after the existing first
    sentence for the new causes.
- **Rationale**: FR-004 without changing what English cases receive (SC-003, the 006 contract stays valid for them).
- **Alternatives considered**: one generic text for all causes (does not say what went wrong).

## D5: Manual command output

- **Decision**: `--file` prints `<label> (<reason>): han=<n> latin=<n>` as today; for `japanese` it appends
  ` kana=<n>`, for `mostlyEnglish` ` words=<n>` (function words). Exit 1 for every send-back cause, 0 otherwise.
- **Rationale**: FR-005; the existing output (`pass (chinese): han=2 latin=2`) and its test stay unchanged.

## D6: Japanese samples in tests and documents

- **Decision**: test samples are Dart string literals written with `\u{...}` escapes (for example the 2026-11-27
  thinking sentence about the device test, and the 015 sentence about the git hook and the feature number); documents
  describe them in English. A test asserts that the escaped sample really contains kana and kanji, so it cannot
  silently degrade to ASCII.
- **Rationale**: FR-006 / FR-007: the language check rejects CJK outside `lib/l10n/app_strings_zh_hant.dart`, and
  escapes are ASCII.

## D8: A calibration mode instead of a throwaway script (`/speckit-analyze` C1)

- **Decision**: `dart tool/reply_language.dart --calibrate <transcript>...` judges, with `replyVerdict()` itself, every
  non-sidechain assistant text block (`minLatinLetters`), thinking block (`minLatinLetters`), Bash description
  (`minDescriptionLetters`) and AskUserQuestion text (`minLatinLetters`) of the given transcripts. It prints one line
  per kind with the count of each reason, then one line per send-back of a text with Han ideographs:
  `<kind> <reason> <transcript file name> <block uuid or tool_use id>`. It never prints text, and always exits 0. Unit
  tests in `test/tool/reply_language_test.dart` write fixture transcripts to a temporary directory (Chinese, English,
  Japanese thinking, a mostly English text, a Chinese and a mostly English Bash description, a sidechain line that must
  be ignored, an unreadable line) and assert the counts, the location lines and that no fixture text appears in the
  output. After implementation it is run on the owner's transcripts (SC-006 part b) and the counts replace the
  calibration table above.
- **Rationale**: Constitution II: SC-006 can no longer rest on a script outside the repository; the measurement is now
  repeatable on the owner's machine after any rule change, and its logic is under `scripts/check.sh`. Locations without
  text keep the owner's transcripts private while letting each send-back be checked locally.
- **Alternatives considered**: a test in `scripts/check.sh` that reads `~/.claude/projects/...` when present (it would
  pass or fail depending on the machine and silently do nothing elsewhere, and would put private text in test logs);
  keeping the throwaway script (not repeatable, not tested).

## D7: Wrappers and integration tests (Constitution II)

- **Decision**: no wrapper and no integration test: the judgement is a pure function and every hook entry point is
  already run end to end by `test/tool/reply_language_test.dart` (hook JSON in, decision JSON out, including the shell
  wrappers of 006). `scripts/integration_test.sh` is not affected.
