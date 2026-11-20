# Quickstart: Validating English Source Text

**Feature**: `002-english-source-text` | **Plan**: [plan.md](plan.md)

Run from the repository root on branch `002-english-source-text`.

## 1. Full check

```bash
scripts/check.sh
```

Expected: `analyze: passed`, `test: passed`, `language: passed`, `language-check tests: passed`;
the test log ends with `+117: All tests passed!`.

## 2. No CJK outside the allow list (SC-001)

```bash
scripts/check_language.sh
```

Expected: passes; the summary no longer lists `lib/` or `test/` as excluded and reports the number of
tolerated lines and entries (81 lines / 78 entries at the start of the feature, never more).

## 3. Every tolerated line is user-visible (SC-005)

Open `scripts/language_allowlist.txt` and read each entry. Expected: every entry is a widget text,
tooltip, hint, display label, on-screen error message, or an `expect` that matches one of those; no
comment, test name or `ArgumentError` message.

## 4. Test names are English (SC-002)

```bash
grep -P '[\x{3000}-\x{303f}\x{3400}-\x{4dbf}\x{4e00}-\x{9fff}\x{ff00}-\x{ffef}]' .dev/logs/test-latest.log | head
```

Expected: no output (no test name in the report contains CJK).

## 5. User-visible text unchanged (SC-003)

```bash
git diff develop -- lib | grep -P '^[-+].*[\x{3000}-\x{303f}\x{3400}-\x{4dbf}\x{4e00}-\x{9fff}\x{ff00}-\x{ffef}]' | grep -vP '^[-+]\s*(//|\*)'
```

Expected: only the two removed `ArgumentError` lines of `lib/indicators/moving_average.dart`; every
other changed CJK line in `lib/` is a comment.

## 6. The guard works (User Story 3, SC-004)

Automated by `scripts/test_check_language.sh` (part of step 1), which covers both a file with tolerated
text and a file without, in throwaway repositories. To see the guard by hand without touching `.dart`
files, probe with an untracked text file containing the CJK character U+6E2C:

```bash
python3 -c 'print("// " + chr(0x6e2c))' > lib/language_probe.txt
scripts/check_language.sh; echo "exit=$?"   # expected: exit=1, lib/language_probe.txt:1 reported
rm lib/language_probe.txt
scripts/check_language.sh; echo "exit=$?"   # expected: exit=0
```
