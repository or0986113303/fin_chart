# Outdated README: Android Emulator and App Description (legacy design format)

- Date: 2026-11-30
- Branch: `019-fix-readme-emulator`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec without copying `plan.md`.
> Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

README is the getting-started guide. Its Android section still says WSL cannot use an emulator and recommends only
wireless debugging on a phone with bare `adb` commands, then F5 on "fin_chart: Android". Since 005 the project starts
the Linux SDK emulator inside WSL (`scripts/emulator.sh`), has separate emulator and phone launch configurations, and
since 014 runs its integration tests on that emulator. The rest of README describes the app before live data, drawings,
alerts, MVRV and the extra markets. Goal: a developer who reads only README picks the emulator, finds the right
launch configuration, and gets a correct picture of the app; and README stays correct after later renames.

## Requirements and Constraints

- The emulator path (check, start, debug) and the phone path (pair / connect / USB, debug), with names that exist.
- The Windows emulator's limit under WSL explained (viewing only).
- Feature summary, limitations and layout matching `develop`.
- English only; no change to scripts, settings or app code; details stay in CLAUDE.md.
- Constitution II: the claims that can be checked mechanically must be checked by a test.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Edit README only, review by reading | smallest change | violates Constitution II; the next rename makes README wrong again unnoticed |
| B | Edit README and add a Dart test that compares README's names with the launch / task files, the scripts and the market sources | catches future drift in `scripts/check.sh`; reuses the `test/tool/` pattern | a test to maintain; prose quality still needs a reader |
| C | Generate README sections (launch list, script list) from the settings files with a script | never drifts | a generator and its tests for one document; generated prose reads poorly |

**Choice**: Option B, because it satisfies Constitution II at a small cost and keeps README hand-written.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph docs
    R["README.md"]:::changed
    C["CLAUDE.md (test list line)"]:::changed
  end
  subgraph tests
    T["test/tool/readme_test.dart"]:::new
  end
  subgraph sources["sources of truth (unchanged)"]
    L["dev_config/vscode/launch.json"]
    K["dev_config/vscode/tasks.json"]
    S["scripts/*.sh usage texts"]
    M["MarketSource (lib/models/market_source.dart)"]
  end
  T --> R
  T --> L
  T --> K
  T --> S
  T --> M
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

The developer flow README section 3 describes:

```mermaid
flowchart TD
  A["Want to run on Android"] --> B{"Emulator or phone?"}
  B -- emulator --> C["scripts/emulator.sh --dry-run"]
  C --> D{"Anything missing?"}
  D -- yes --> E["Apply the printed fixes"] --> C
  D -- no --> F["F5: fin_chart: Android emulator (debug)"]
  F --> G["Pre-launch task starts the emulator and waits"] --> H["App runs on the emulator"]
  B -- phone --> I["scripts/android_device.sh pair / connect, or usb"]
  I --> J["Select the phone in the status bar"]
  J --> K["F5: fin_chart: Android device (debug; ...)"]
  K --> L{"Pre-launch check: ready phone?"}
  L -- no --> I
  L -- yes --> M["App runs on the phone"]
```

### Class diagram (inheritance and dependencies)

No class is added; the test depends on one existing enum.

```mermaid
classDiagram
  class readme_test {
    <<test file>>
  }
  class MarketSource {
    <<enum>>
    +String displayName
  }
  readme_test ..> MarketSource : reads values
```

### Data and persistence

None.

## Impact on Existing Code

- `README.md`: sections 1 (one sentence about working on the Windows drive), 2 (Android rows of the table), 3
  (rewritten), 4 (layout), 5 (limitations), and the feature list at the top.
- `test/tool/readme_test.dart`: new.
- `CLAUDE.md`: the test list mentions the README test. No stored data.

## Test Plan

- Unit tests: `readme_test.dart` checks that the wrong emulator sentence and the "not implemented" live-data line are
  gone, every quoted launch configuration and task exists, every script path and option exists in the script's usage,
  every market source and MVRV are named, and the layout names every script and folder.
- State / persistence: none.
- Widget flows: none.
- Review: the owner follows section 3 on the prepared machine.

## Open Items

- None.

## Decision Log

- 2026-11-30, T001: the usage texts of the scripts have different forms (`scripts/emulator.sh --wait [AVD]` in a
  `usage()` text, `# Usage: scripts/check.sh [--fix]` and `[--device-only | --web-only]` in comment headers). Rule R6
  was planned as "`scripts/<name>.sh <word>` appears in the usage"; it became "the word is a whole token of the usage
  lines" (contracts/readme.md R6, data-model.md `Script`), so options inside brackets count.
- 2026-11-30, T008: the test's section reader first used `\z` for the end of the text; Dart regular expressions
  have no `\z` (it matches the letter z), so section 3 was cut at "unauthorized". The reader now splits the text
  before every level-2 heading. Launch configuration and task names are kept on one line in README, since R3–R5
  match them exactly.
- Status: Implemented.
