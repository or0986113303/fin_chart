# Quickstart: README Says WSL Cannot Use an Android Emulator

## Automated checks

```bash
scripts/test.sh test/tool/readme_test.dart   # the README rules R1-R9 of contracts/readme.md
scripts/check.sh                             # analyzer, all tests, language check (R10)
```

Expected: every test passes. To see the test catch the original bug, temporarily put the old sentence ("WSL cannot use
the Windows Android emulator directly") or the old configuration name "fin_chart: Android" back into README: the
test fails naming R1 or R4 and the text. Restore README afterwards.

## Owner review (supplements the test)

1. Read README section 3 on its own and follow it on the prepared machine: `scripts/emulator.sh --dry-run` reports
   nothing missing, F5 with "fin_chart: Android emulator (debug)" starts the emulator and the app (SC-003).
2. Skim sections 1, 2, 4 and 5 against CLAUDE.md: no statement contradicts it (SC-004).
