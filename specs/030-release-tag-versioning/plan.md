# Implementation Plan: Release Tags, GitHub Releases and Version Numbers

**Branch**: `030-release-tag-versioning` | **Date**: 2026-12-11 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/030-release-tag-versioning/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

After every merged `develop` → `main` pull request the assistant asks the owner whether it becomes a release
(research D1). A yes runs `scripts/release.sh publish`: it proposes the version by the written rule (semantic versions
below 1.0, feature → MINOR, fixes or documents → PATCH, BUILD + 1; D3) from the specification directories added since
the previous release (D4), builds a release APK signed with the debug key from the merge commit with that version
(D2, D6), verifies the APK's version and signer, and publishes the tag and the GitHub release through a draft so that
nothing is half published (D7). Every decision is a comment on the pull request; pending decisions are shown at
session start; a check item verifies the releases on GitHub (D8). The app gains an About entry showing its version or
"development build" (D9). The version lives in the tag only (D2, a change of FR-007 made during planning).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`; Bash for the release script

**Primary Dependencies**: Flutter SDK, `material_ui`; no new package (research D10). Tools already required: `git`,
`gh`, `flutter`, Android SDK build-tools (`aapt2`, `apksigner`)

**Storage**: none in the app; tags and releases on GitHub, decision comments on pull requests

**Testing**: `flutter test` via `scripts/test.sh` (`test/tool/release_plan_test.dart`, `test/widget/app_flow_test.dart`,
`test/l10n/`); `scripts/test_release.sh` (fake `gh` / `flutter` / `aapt2` / `apksigner`, throwaway repositories);
the read-only `github-releases` item against the real GitHub; `scripts/check.sh`

**Target Platform**: Android and Web (the about entry); the release artefact is Android only

**Project Type**: mobile-app (Flutter, single project) plus development tooling

**Performance Goals**: N/A for the app; `publish` takes the APK build time plus a few GitHub requests

**Constraints**: `develop` / `main` protected (no pushes); public repository (nothing secret in releases); no key
material; every repository file in English

**Scale/Scope**: one script with five subcommands, one Dart tool, one menu entry, three texts, two check items

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass (spec with three owner clarifications; FR-007 changed in planning with its reason, to be confirmed with the design summary) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); development tooling that calls external tools or services has script tests with fake tools plus automated verification against the real service where one exists; manual checks only supplement | pass: rule, proposal, notes and refusals are pure Dart (`tool/release_plan.dart`) under `flutter test`; the script under `scripts/test_release.sh` with fake tools (FR-001–FR-012, SC-001, SC-004); the real GitHub through `github-releases` (SC-002); the real APK's version and signer verified by the script itself before every publish (D6); about dialog by widget tests. Wrappers: no new app wrapper (`String.fromEnvironment` is resolved at compile time and injected through `FinChartApp(appVersion:)`). The assistant's question itself (FR-001) is a CLAUDE.md rule; its testable guarantee is the session-start listing of undecided merges (`pending`, script tests); SC-003 is tested as one read-only proposal holding every shown field and one publish command reading no input |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: two items added; the "not verified" case of `scripts/check.sh` is extended to `github-releases` with the same meaning as for `github-settings` |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no package (D9 rejects `package_info_plus`) |

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md`, `specs/020-github-ci-checks/` (check flows, protection, D8: `develop`
does not follow `main`), `specs/021-commit-checks-by-change/` (item kinds), `specs/027-local-timing-checks/` (local-only
items), `specs/017-market-sources-icons/` (licence notice), `specs/003-i18n-language-setting/` (texts), CLAUDE.md
"Git Branches" (releases).

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Development checks: `check.sh`, `check_items.sh`, report / verify / protection scripts; no release tooling. App: watchlist menu with the language entry only; `addAppLicenses()` registers a notice no screen shows | `scripts/release.sh` (propose / publish / decline / pending / check), `tool/release_plan.dart` (pure rule, proposal, notes, validation), `scripts/test_release.sh`; items `release-script-tests` (both, code) and `github-releases` (local, code); `docs/RELEASING.md`; About entry in the watchlist menu | added: `scripts/release.sh`, `scripts/test_release.sh`, `tool/release_plan.dart`, `test/tool/release_plan_test.dart`, `lib/util/app_version.dart`, `docs/RELEASING.md`; changed: `scripts/check_items.sh`, `scripts/check.sh` (not-verified case), `dev_config/claude/hooks/session_start.sh`, `lib/app.dart`, `lib/screens/watchlist_screen.dart`, `lib/l10n/app_strings*.dart`, `pubspec.yaml` (comment only), `.github/workflows/checks.yml` (generated matrix gains `release-script-tests` through `--ci-json`), README check table, CLAUDE.md |
| Flows | Release = pull request `develop` → `main`, merged on GitHub; nothing afterwards | Merge → `propose` → owner's question → `publish` (validate → worktree build → APK checks → draft → verify → publish → tag → comment) or `decline` (comment); SessionStart shows pending decisions | new flow "Releasing" in architecture.md; session start gains one call |
| Classes | `FinChartApp(...)`, `WatchlistScreen(...)`; `AppStrings` | `FinChartApp(appVersion:)` → `WatchlistScreen(appVersion:)`; `AppVersion` + `parseAppVersion()`; `AppStrings.aboutMenu`, `appVersion(version, build)`, `developmentBuild`; tool: `ReleaseVersion`, `ReleaseKind`, `ReleaseFeature`, `ReleaseProposal`, `validateRelease()` | changed constructors (optional, default from the define); three `AppStrings` members in both languages |
| Stored data | none for releases; `pubspec.yaml` `version: 0.1.0+1` unused | none in the app; tags `v*`, releases, decision comments on GitHub; `pubspec.yaml` version stays and is commented as not the release version | no migration |

**Conflicts with the current design**: none. FR-007 of this feature's own spec was changed in planning (version only in
the tag, research D2) because storing it in the project would need an extra pull request into the protected `develop`;
recorded in the spec and to be confirmed by the owner with the design summary.

**`specs/architecture.md` update required**: yes: component diagram (development checks: release script, tool, items;
watchlist About), main flow "Releasing", class diagram (`AppVersion`, `FinChartApp.appVersion`,
`WatchlistScreen.appVersion`), Stored Data (GitHub tags / releases / comments, none in the app), Decision Log (030).

## Project Structure

### Documentation (this feature)

```text
specs/030-release-tag-versioning/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/
│   └── release-flow.md  # Phase 1 output (/speckit-plan command)
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── util/app_version.dart              # new: appVersionDefine, AppVersion, parseAppVersion()
├── app.dart                           # FinChartApp(appVersion:)
├── screens/watchlist_screen.dart      # menu-about → about dialog
└── l10n/app_strings*.dart             # aboutMenu, appVersion(), developmentBuild

tool/release_plan.dart                 # new: rule, proposal, notes, validation (pure + command line)
scripts/release.sh                     # new: propose / publish / decline / pending / check
scripts/test_release.sh                # new: script tests with fake tools
scripts/check_items.sh, scripts/check.sh
dev_config/claude/hooks/session_start.sh
docs/RELEASING.md                      # new: the version rule and the release steps

test/
├── tool/release_plan_test.dart        # new
├── util/app_version_test.dart         # new
├── widget/app_flow_test.dart          # about dialog flows
└── l10n/                              # the new texts in both languages
```

**Structure Decision**: release logic that can be pure lives in `tool/release_plan.dart` (like `tool/verify_checks.dart`
of 020) and is called by the Bash script that drives git, gh and flutter; the app only reads a compile-time define.

## Complexity Tracking

No violations.
