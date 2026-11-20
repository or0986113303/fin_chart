# Contract: `scripts/check_language.sh`

**Feature**: `002-english-source-text` | **Plan**: [../plan.md](../plan.md)

The language check is the interface other tools depend on: `scripts/check.sh`, the pre-commit hook,
the Spec Kit task phases, and `scripts/test_check_language.sh`.

## Invocation

```text
scripts/check_language.sh
```

No arguments. Runs from any directory (it changes to the repository root through `scripts/_env.sh`).

## Scope

- Scanned: tracked files and untracked files that are not ignored, binary files skipped.
- Excluded paths (array `EXCLUDED` at the top of the script):
  - `scripts/language_allowlist.txt` (holds the tolerated text) — new in 002
  - `.specify/scripts/`, `.specify/extensions/`, `.claude/skills/speckit-*`, `dev_config/claude/skills/speckit-*` (Spec Kit generated, unchanged from 001)
  - `lib/` and `test/` are **no longer** excluded.
- CJK characters: U+3000–U+303F, U+3400–U+4DBF, U+4E00–U+9FFF, U+F900–U+FAFF, U+FF00–U+FFEF (unchanged).

## Allow list

`scripts/language_allowlist.txt`; format and validation in [../data-model.md](../data-model.md).
A missing file is treated as an empty list.

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | No CJK text outside the allow list, and every allow list entry matches a line |
| 1 | CJK text found outside the allow list, a stale entry, a malformed entry, or a duplicate entry |
| other | `git grep` failed (exit code passed through) |

## Output

- stdout, prefixed with `[language]`:
  - success: one line, including the excluded paths, the number of tolerated lines and the number of allow list entries;
  - failure: up to 40 offending lines as `path:line:content` (cut at 160 characters), then stale or
    malformed entries, then a total count.
- `.dev/logs/language-latest.log`: the full list of offending lines, stale and malformed entries
  (empty on success).

## Compatibility

- `scripts/check.sh` keeps reading only the exit code; its summary line stays `language: passed|FAILED`.
- `scripts/check.sh` additionally runs `scripts/test_check_language.sh` and reports it as
  `language-check tests: passed|FAILED`.
