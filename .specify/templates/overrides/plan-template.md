# Implementation Plan: [FEATURE]

**Branch**: `[###-feature-name]` | **Date**: [DATE] | **Spec**: [link]

**Input**: Feature specification from `/specs/[###-feature-name]/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

[Extract from feature spec: primary requirement + technical approach from research]

## Technical Context

<!--
  ACTION REQUIRED: Replace the content in this section with the technical details
  for this feature. The defaults below describe the project; keep them unless the
  feature changes them.
-->

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences` [+ new packages with their reason, Constitution IV]

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart` [new keys or N/A]

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: [domain-specific, e.g., chart stays at 60 fps with 1000 candles, or N/A]

**Constraints**: [domain-specific, e.g., public Binance market data only, no API key]

**Scale/Scope**: [screens, widgets, indicators affected]

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | [pass / fail + reason] |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); development tooling that calls external tools or services has script tests with fake tools plus automated verification against the real service where one exists; manual checks only supplement | [pass / fail + reason; wrappers: name → group, or "no new wrapper"] |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | [pass / fail + reason] |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | [pass / N/A] |

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md`, [related `specs/NNN-*/` and `specs/legacy/*.md`]

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | [what exists] | [what changes] | [files added / changed / removed] |
| Flows | | | |
| Classes | | | [classes and members added / changed / removed] |
| Stored data | | | [new keys, format changes, compatibility] |

**Conflicts with the current design**: [none | each conflict with its justification]

**`specs/architecture.md` update required**: [yes: sections to update | no]

## Project Structure

### Documentation (this feature)

```text
specs/[###-feature]/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/           # Phase 1 output (/speckit-plan command)
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)
<!--
  ACTION REQUIRED: Keep only the directories this feature touches and name the
  real files. The layout is described in CLAUDE.md "Architecture".
-->

```text
lib/
├── models/        # plain data and config classes
├── indicators/    # pure functions, List<double?> output
├── data/          # MarketRepository implementations, SettingsStore
├── state/         # AppState (ChangeNotifier)
├── routing/       # AppRoute
├── screens/
├── widgets/
└── util/

test/
├── indicators/
├── data/
├── state/
├── util/
└── widget/
```

**Structure Decision**: [Document the files this feature adds or changes]

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| [e.g., new package] | [current need] | [why the SDK is insufficient] |
