# Contract: README.md

The rules `README.md` keeps, checked by `test/tool/readme_test.dart` (research D2, D3). Paths are relative to the
repository root, where `scripts/test.sh` runs.

## Required content

| Rule | Source of truth | Requirement |
| --- | --- | --- |
| R1. No sentence contains "cannot use" followed by "emulator" (case-insensitive) | — | FR-001, SC-001 |
| R2. Section 3 names `scripts/emulator.sh --dry-run`, `scripts/emulator.sh --wait` and the configuration "fin_chart: Android emulator (debug)" | `scripts/emulator.sh`, `dev_config/vscode/launch.json` | FR-002 |
| R3. Section 3 names `scripts/android_device.sh` and the configuration "fin_chart: Android device (debug; the phone selected in the status bar)", and the Windows emulator's viewing-only use (`scripts/emulator.sh --windows`) | same | FR-003 |
| R4. Every double-quoted text starting with `fin_chart: ` is the full `name` of a launch configuration | `dev_config/vscode/launch.json` | FR-004, SC-002 |
| R5. Every quoted text after the word `task` / `Task` is the full `label` of a task | `dev_config/vscode/tasks.json` | FR-004, SC-002 |
| R6. Every `scripts/<name>.sh` exists; a following word in the same code span (`--wait`, `pair`, ...) appears in that script's usage as `scripts/<name>.sh <word>` | `scripts/` | FR-004, SC-002 |
| R7. README names every `MarketSource.displayName` and `MVRV` | `lib/models/market_source.dart` | FR-005 |
| R8. No sentence contains "not implemented" together with "live" or "stream" (case-insensitive) | — | FR-006 |
| R9. The layout names every `scripts/*.sh` base name except `_env` and the `test_*` family (named `test_*`), and the folders `lib/`, `test/`, `integration_test/`, `tool/`, `specs/`, `scripts/`, `dev_config/` | `scripts/`, repository root | FR-007 |
| R10. README contains no CJK text | `scripts/check_language.sh` (existing) | FR-008 |

A failure names the rule and the offending text (for example the unknown configuration name), so the fix is obvious.

## Not checked automatically

Whether the prose is clear enough to reach a debug session from section 3 alone (SC-003) and whether every
statement agrees with CLAUDE.md beyond the rules above (SC-004) are reviewed by the owner; the review supplements the
test and never replaces it.
