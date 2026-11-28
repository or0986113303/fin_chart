# Data Model: Reply-Language Hooks Let Japanese and Mostly English Text Through

**Feature**: `016-fix-reply-kana` | **Date**: 2026-11-28

No stored data changes: the hook state files (`.dev/hooks/<session_id>.json`) keep their format.

- **ReplyReason** (`tool/reply_language.dart`, enum): adds `japanese` and `mostlyEnglish`. `chinese`, `tooShort`,
  `english`, `alreadySentBack`, `unreadable` unchanged.
- **ReplyVerdict** (final class): adds `kanaCount` (int, default 0) and `functionWordCount` (int, default 0);
  `sendBack` is true for `english`, `japanese`, `mostlyEnglish`. Rules in [contracts/verdict.md](contracts/verdict.md).
- **Constants** (new): the kana letter ranges (`kanaRanges`, like `hanRanges`), the function-word set
  (`englishFunctionWords`, 64 words, research D2), `mostlyEnglishRatio = 5`, `mostlyEnglishMinWords = 3`.
