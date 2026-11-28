# Quickstart: Reply-Language Hooks Let Japanese and Mostly English Text Through

**Feature**: `016-fix-reply-kana`

## Automated verification (the proof, Constitution II)

1. `scripts/test.sh test/tool/reply_language_test.dart`: the existing groups pass unchanged (SC-003), and the new
   cases pass:
   - verdicts: the recorded Japanese samples (escaped, D6) → `japanese`; kana only → `japanese`; kana inside backticks
     or a path → not counted; shared full-width punctuation alone → not kana; at least 5 English paragraphs with one or
     two Chinese words → `mostlyEnglish` (SC-005); Chinese with English terms, the hooks block followed by Chinese, a
     long Chinese report quoting English → `chinese`; boundaries of the ratio and the word count;
   - every guard end to end: Stop (final reply and other texts), post-tool (message and thinking), pre-tool (Bash
     description and question), each once only (SC-001, SC-004);
   - manual command output and exit codes for both new reasons.
2. `scripts/check.sh`: analyzer zero issues, every test, the language check (no CJK added: escapes only, FR-007).
3. Calibration (SC-006 part b): `dart tool/reply_language.dart --calibrate ~/.claude/projects/<project>/*.jsonl` on the
   owner's machine (counts and locations only, contracts/verdict.md); expected: every send-back of a text with Han
   ideographs is a true drift (look each location up locally), the counts go into research.md. Its logic is tested on
   fixture transcripts in step 1; part a (a test for every legitimate pattern) is in step 1 too.

## Optional manual look (supplement only)

- In a session, write one message between tool calls in Japanese on purpose: the next tool result carries the
  post-tool report with `[Japanese]`.
