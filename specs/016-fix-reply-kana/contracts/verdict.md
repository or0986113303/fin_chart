# Contract: reply-language verdict (016)

Extends `specs/004-dev-guardrails/contracts/guardrails.md` and `specs/006-reply-language-guards/contracts/guardrails.md`.
Everything not listed here (hook wiring, once-only state, transcript reading, never blocking on bad input) is unchanged.

## `replyVerdict(text, {minLatin})`

Counts on `replyProse(text)` (code, paths and identifiers removed, unchanged):

| Count | What |
| --- | --- |
| `hanCount` | Han ideographs (`hanRanges`, unchanged) |
| `kanaCount` | kana letters: U+3041–U+3096, U+30A1–U+30FA, U+31F0–U+31FF (research D1) |
| `latinCount` | ASCII letters (unchanged) |
| `functionWordCount` | whole ASCII words of the prose in the fixed function-word list, ignoring case (research D2, 64 words) |

Reason, first rule that applies:

| # | Condition | Reason | Sent back |
| --- | --- | --- | --- |
| 1 | `kanaCount > 0` | `japanese` | yes |
| 2 | `hanCount == 0` and `latinCount < minLatin` | `tooShort` | no |
| 3 | `hanCount == 0` | `english` | yes |
| 4 | `latinCount >= minLatin` and `latinCount >= 5 * hanCount` and `functionWordCount >= 3` | `mostlyEnglish` | yes |
| 5 | otherwise | `chinese` | no |

`minLatin` is 30 (`minLatinLetters`) for replies, messages, thinking and questions, 10 (`minDescriptionLetters`) for
Bash descriptions, as today. `alreadySentBack` and `unreadable` come from `hookVerdict()` as today.

## Texts

| Guard | `english` | `japanese` | `mostlyEnglish` |
| --- | --- | --- | --- |
| Stop, final reply only | `sendBackReason` (unchanged) | "The final reply is in Japanese (it contains kana)." + the instruction of `sendBackReason` | "The final reply is mostly English with only a few Chinese words." + the same instruction |
| Stop, other texts of the turn (`turnReason`) | passage quoted as today | passage prefixed `[Japanese] ` | passage prefixed `[mostly English] ` |
| Post-tool (`stepReason`) | passage quoted as today | `[Japanese] ` (after `thinking: ` for thinking) | `[mostly English] ` |
| Pre-tool Bash description | `bashDescriptionReason` (unchanged) | first sentence + "It is in Japanese (it contains kana)." + the rest | first sentence + "It is mostly English with only a few Chinese words." + the rest |
| Pre-tool question | `askUserQuestionReason` (unchanged) | same insertion as the description | same insertion |

## Manual command

`dart tool/reply_language.dart --file <path> [--min <letters>]`:

| Reason | Output (one line) | Exit |
| --- | --- | --- |
| `chinese`, `tooShort`, `english` | `<pass / send back> (<reason>): han=<n> latin=<n>` (unchanged) | 0 / 0 / 1 |
| `japanese` | `send back (japanese): han=<n> latin=<n> kana=<n>` | 1 |
| `mostlyEnglish` | `send back (mostlyEnglish): han=<n> latin=<n> words=<n>` | 1 |
