---

description: "Task list for 030 release tags, GitHub releases and version numbers"
---

# Tasks: Release Tags, GitHub Releases and Version Numbers

**Input**: Design documents from `/specs/030-release-tag-versioning/`

**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no app wrapper (plan, Constitution Check II); its
external tools are covered by `scripts/test_release.sh` with fakes and by the read-only `github-releases` item.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- `scripts/check.sh` includes the integration tests (emulator and headless Chrome), and the pre-commit
  hook runs it for every commit; its per-item results are reported to GitHub on push and are required
  for every pull request into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: The remaining design documents and the design confirmation (CLAUDE.md steps 4–5), then the structure
the feature needs. No package is added (research D10).

- [X] T001 [P] Write `specs/030-release-tag-versioning/legacy-design.md` from `.specify/templates/overrides/legacy-design-template.md`, from the spec without copying plan.md (background, at least two options, component / flow / class Mermaid diagrams)
- [X] T002 [P] Write `specs/030-release-tag-versioning/format-comparison.md` from `.specify/templates/overrides/format-comparison-template.md` (how the two formats differ; the post-implementation part stays open until T048)
- [X] T003 Summarize the design to the owner and wait for the confirmation, including the FR-007 change of research D2 (version only in the tag); record the answer in spec.md Clarifications
- [X] T004 Add the comment above `version:` in `pubspec.yaml` saying it is not the release version and pointing at `docs/RELEASING.md` (research D2; the value `0.1.0+1` stays)
- [X] T005 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure release logic and the script skeleton with its test harness and check item, which every user
story uses

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T006 [P] Unit tests in `test/tool/release_plan_test.dart` for `ReleaseVersion` (data-model.md ReleaseVersion.major / .minor / .patch: parse with and without `v`, leading zeros, pre-release and metadata refused, order, `tag` / `text`) and `next()` for both `ReleaseKind` values
- [X] T007 [P] Unit tests in `test/tool/release_plan_test.dart` (second group) for features and kind: `ReleaseFeature` from added directories and the `specs/README.md` rows (data-model.md ReleaseFeature.directory / .number / .content / .link / .isFix), number order, `Bug fix:` rows, the link taken from the row (001 → `001-spec-kit-integration/design.md`), no directory → fixesOrDocuments, a directory without a row → `unindexed`
- [X] T008 [P] Unit tests in `test/tool/release_plan_test.dart` (third group) for the proposal: first release from `0.1.0` / build 1 → `0.2.0` / build 2, later releases (data-model.md ReleaseProposal.previous / .previousBuild / .version / .build / .assetName), the owner's version accepted or refused with `form` / `notGreater` / `tagged` (data-model.md Validation), the build machine line read back from a release body
- [X] T009 [P] Unit tests in `test/tool/release_plan_test.dart` (fourth group) for the notes of research D5 (data-model.md ReleaseProposal.notes): title, version and build line, Features and Bug fixes lists with links at the tag that follow each row's target (data-model.md ReleaseFeature.link), the debug-signed APK section, the final machine line; no Bug fixes heading when there are none
- [X] T010 Implement `ReleaseVersion`, `ReleaseKind`, `ReleaseFeature`, `ReleaseProposal`, `validateRelease()` and the notes builder as pure functions in `tool/release_plan.dart` until T006–T009 pass (data-model.md ReleaseVersion.major / .minor / .patch; ReleaseFeature.directory / .number / .content / .link / .isFix; ReleaseProposal.previous / .previousBuild / .kind / .version / .build / .features / .notes / .assetName; Validation reasons `form` / `notGreater` / `tagged` / `unindexed`)
- [X] T011 Command line of `tool/release_plan.dart`: `propose` (inputs: previous tag or none, previous release body, existing tags, added directories, the index file, repository URL, optional `--version`) printing the proposal as JSON or `refused: <reason>: <detail>` with exit 4; tests of the command line in `test/tool/release_plan_test.dart` (fifth group, run through `Process.run` like `test/tool/verify_checks_test.dart`)
- [X] T012 [P] Create `scripts/test_release.sh`: throwaway git repositories with a `develop` / `main` history and `specs/` trees, fake `gh` (pull requests, comments, releases, drafts, failures per call), fake `flutter` (writes an APK file, records its arguments), fake `aapt2` / `apksigner` (configurable version and signer), selected through `FIN_CHART_GH`, `FIN_CHART_FLUTTER`, `FIN_CHART_AAPT2`, `FIN_CHART_APKSIGNER`; first cases: usage (exit 2) and a missing tool (exit 7) per contracts/release-flow.md R2
- [X] T013 Create `scripts/release.sh` skeleton: usage, tool lookup with the environment overrides of T012 (exit 7 when missing), repository name from `gh repo view`, pull request lookup (`gh pr view <pr> --json`), subcommand dispatch; T012 passes
- [X] T014 Add the item `release-script-tests|both|both|code|capture|release-script-tests-latest.log|bash scripts/test_release.sh` to `scripts/check_items.sh` after `check-report-tests`; extend the expected list of `test/consistency/check_items_test.dart` ('--list names the items ... in run order') and the check table of `README.md`
- [X] T015 Show the owner `scripts/github_protection.sh --show` (now requiring `local/release-script-tests` and `ci/release-script-tests`) and `--apply` on approval, so that `github-settings` passes; without approval stop before the next `scripts/check.sh`
- [X] T016 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Decide on a release at every merge into main (Priority: P1) 🎯 MVP

**Goal**: after every merged `develop` → `main` pull request the owner is asked; a yes publishes a tag and a release, a
no is recorded; nothing is half published (FR-001–FR-003, FR-010–FR-012, SC-001)

**Independent Test**: in a throwaway repository with fake `gh`, decline one merged pull request and publish the next;
only the second has a tag and a release, both have decision comments, `pending` lists neither

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T017 [P] [US1] Script tests in `scripts/test_release.sh` for `propose <pr>`: prints the proposal of T011 for a merged `develop` → `main` pull request with every field the owner's question shows (version, build, kind, features, asset name; SC-003), changes nothing (no comment, no release), refuses a pull request into `develop`, from another branch, or not merged (contracts/release-flow.md R1, R2)
- [X] T018 [P] [US1] Script tests in `scripts/test_release.sh` for `decline` and `pending`: the decision comment of data-model.md ReleaseDecision (`Release decision: no`), `decided` on a second decline, pending lists only merged `develop` → `main` pull requests whose merge commit contains `scripts/release.sh` and that lack a comment, newest first; earlier merges never listed; an older pending pull request may be declined but not published; GitHub unreachable → exit 3 (R2, R2.5, FR-001)
- [X] T019 [P] [US1] Script tests in `scripts/test_release.sh` for `publish`: draft with the one asset → verified → published at the merge commit → decision comment with version, build and link; the APK built from the merge commit in `.dev/release/<tag>/` (fake flutter records the commit and `--build-name` / `--build-number` / `--dart-define=FIN_CHART_VERSION=`), worktree removed; refused unless newest and pending (`notNewest`, `decided`); runs to the end with standard input closed (SC-003); never a `git push`, protection call or `--no-verify` (R2.1–R2.4)
- [X] T020 [P] [US1] Script tests in `scripts/test_release.sh` for failures: a fake failure at the build, the draft creation, the upload check and the publish step each leaves no release, draft or tag (draft deleted) and exits 5 naming what exists; a failure after publishing (comment) reports the published release (R2.3, FR-010)
- [X] T021 [US1] Script tests in `scripts/test_release.sh` for the SessionStart reminder (no test covers `dev_config/claude/hooks/session_start.sh` today): run it with `CLAUDE_PROJECT_DIR` set to a throwaway directory whose `scripts/release.sh` is a fake; one line per pending pull request, nothing when none, nothing when `pending` exits 3 or exceeds 10 s; the existing output (session_show) unchanged (contracts/release-flow.md R3, FR-001)

### Implementation for User Story 1

- [X] T022 [US1] Implement `propose` in `scripts/release.sh`: merged check, previous tag (`git describe`-free: newest `v*` tag reachable from the merge commit), previous release body (`gh release view`), added `specs/NNN-*` directories between the two trees, call `tool/release_plan.dart propose` (research D3–D5); T017 passes
- [X] T023 [US1] Implement `decline` and `pending` in `scripts/release.sh` (data-model.md ReleaseDecision: the marker line and the `Release decision: no` line; Validation reason `decided`; research D8); T018 passes
- [X] T024 [US1] Implement `publish` in `scripts/release.sh`: validation, worktree build with the version arguments, rename to data-model.md ReleaseProposal.assetName, draft → `gh release view` asset check → `--draft=false` → `git fetch --tags` → comment (data-model.md ReleaseDecision: the `Release decision: v<version> (build <BUILD>)` line); Validation reasons `notNewest` / `decided`; the release as data-model.md Release.tag (at the merge commit, created on publish) / .title / .body (the proposal's notes) / .assets (exactly the APK) / .state (published, not a pre-release); cleanup on failure (research D6–D7); T019–T020 pass with fake `aapt2` / `apksigner` returning the expected values
- [X] T025 [US1] Add the reminder to `dev_config/claude/hooks/session_start.sh` (`timeout 10 bash scripts/release.sh pending`, contracts/release-flow.md R3) and run `scripts/install_dev_config.sh -y` to mirror it into `.claude/`; T021 passes
- [X] T026 [US1] Add "Releases" to CLAUDE.md "Git Branches": after merging a `develop` → `main` pull request, run `scripts/release.sh propose <pr>` and ask the owner with `AskUserQuestion` (publish the proposal / another version / no release), then `publish` or `decline`; never release without the owner's yes (contracts/release-flow.md R1)
- [X] T027 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - One version number rule (Priority: P1)

**Goal**: the written rule, the refusals, the APK carrying the version, the app showing it, and the releases on GitHub
verified (FR-004–FR-007, SC-002, SC-004)

**Independent Test**: from a list of added features the proposed version is the rule's; a bad version is refused before
anything is built; an APK whose version or signer differs is refused before publishing; the about dialog shows the
injected version or "development build"; `github-releases` passes on a consistent fake GitHub and fails on each kind
of inconsistency

### Tests for User Story 2

- [X] T028 [P] [US2] Script tests in `scripts/test_release.sh` for `--version` on `propose` and `publish`: accepted when greater and untagged, refused with `form` / `notGreater` / `tagged` (also a tag only on GitHub) before the fake flutter is called (data-model.md Validation)
- [X] T029 [P] [US2] Script tests in `scripts/test_release.sh` for the APK checks: fake `aapt2` reporting another `versionName` or `versionCode`, fake `apksigner` reporting a signer other than `CN=Android Debug` → refused, no draft created (research D6)
- [X] T030 [P] [US2] Script tests in `scripts/test_release.sh` for `check`: consistent releases → `github-releases: ok (<n> releases)`; no release → `ok (0 releases)`; each of a draft, a pre-release, a tag not in the form, a tag not on `main`'s first-parent history, a version or build not growing, a missing / extra / misnamed asset, notes without the APK notice → exit 1 naming it; GitHub unreachable → exit 3 (research D8)
- [X] T031 [P] [US2] Script tests in `scripts/test_check_report.sh` (next to P4) for `github-releases` exiting 3 shown as "not verified" without failing the run
- [X] T032 [P] [US2] Unit tests in `test/util/app_version_test.dart` for `parseAppVersion()` (data-model.md "App version": `0.2.0+2` → version and build; empty, missing build, bad form → null)
- [X] T033 [P] [US2] Unit tests in `test/l10n/` for `AppStrings.aboutMenu`, `appVersion(version, build)` (value placement) and `developmentBuild` in both languages
- [X] T034 [P] [US2] Widget flow tests in `test/widget/app_flow_test.dart`: the watchlist menu shows `menu-about` after the language entry; it opens `about-dialog` with `fin_chart` and `0.2.0 (build 2)` for `FinChartApp(appVersion: '0.2.0+2')`, or the development build text without one; its licences button opens the licence page listing web3icons; both languages (contracts/release-flow.md R5)

### Implementation for User Story 2

- [X] T035 [US2] Implement the version checks of `propose` / `publish` and the APK checks (`aapt2 dump badging`, `apksigner verify --print-certs`) in `scripts/release.sh`; T028–T029 pass
- [X] T036 [US2] Implement `check` in `scripts/release.sh`, verifying every release against data-model.md Release.tag / .title / .body / .assets / .state and the growing ReleaseVersion order and build (ReleaseProposal.build) of research D8; T030 passes
- [X] T037 [US2] Add `github-releases|local|local|code|capture|github-releases-latest.log|bash scripts/release.sh check` to `scripts/check_items.sh` after `github-settings`; extend the not-verified case of `scripts/check.sh` to `github-releases`; extend `test/consistency/check_items_test.dart` and the check table of `README.md`; T031 passes
- [X] T038 [US2] Show the owner `scripts/github_protection.sh --show` (now also requiring `local/github-releases`) and `--apply` on approval, so that `github-settings` passes; without approval stop before the next `scripts/check.sh`
- [X] T039 [P] [US2] Create `lib/util/app_version.dart`: `appVersionDefine`, `AppVersion`, `parseAppVersion()` (data-model.md App version: AppVersion.version / .build, appVersionDefine, parseAppVersion); T032 passes
- [X] T040 [P] [US2] Add `aboutMenu`, `appVersion(version, build)` and `developmentBuild` to `lib/l10n/app_strings.dart`, then implement them in `lib/l10n/app_strings_zh_hant.dart` and `lib/l10n/app_strings_en.dart` (separate edits, definition first); T033 passes
- [X] T041 [US2] Add `appVersion` to `FinChartApp` in `lib/app.dart` (default `appVersionDefine`) and pass it to `WatchlistScreen`; add `menu-about` and the about dialog to `lib/screens/watchlist_screen.dart`; T034 passes
- [X] T042 [US2] Write `docs/RELEASING.md`: the version rule of research D3, where the version lives (D2), the steps of contracts/release-flow.md R1–R2 and the debug-signed APK notice
- [X] T043 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - Agreed release contents (Priority: P2)

**Goal**: the release carries exactly the agreed notes and APK, built from the tagged commit (FR-008, FR-009, SC-004)

**Independent Test**: publish in a throwaway repository with fake `gh` and compare the release's notes and assets with
the agreed list; a failing build publishes nothing

### Tests for User Story 3

- [X] T044 [P] [US3] Script tests in `scripts/test_release.sh`: the published body equals the proposal's notes (features once each, by number and content, links at the tag; the APK notice); the release carries exactly `fin_chart-v<version>-debug-signed.apk` and no other file; the APK comes from the merge commit even when the working tree differs; the first release lists every `specs/NNN-*` directory of the tree (spec edge case)

### Implementation for User Story 3

- [X] T045 [US3] Make `scripts/release.sh publish` pass T044: upload only the renamed APK (no other file of the build directory), use the proposal's notes file as the body unchanged, and build from the merge commit's worktree; list in this task what changed
  - Changed: nothing. T024's `publish` already uploads only the renamed APK, passes `notes.md` as the body and builds
    in the merge commit's worktree, so T044's cases (99-106) passed on their first run. They were checked against two
    mutations of the script on a scratch copy: uploading the build directory's `.sha1` file as well failed 105 and
    106, changing the notes passed to `gh release create` failed 99.
- [X] T046 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: All user stories are independently functional

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T047 Update `specs/architecture.md` as listed in plan.md Design Delta: component diagram (release script, tool, items; About), main flow "Releasing", class diagram (`AppVersion`, `FinChartApp.appVersion`, `WatchlistScreen.appVersion`), Stored Data (GitHub tags / releases / comments), Decision Log (030)
- [X] T048 Dual design documents: update `format-comparison.md` with what the implementation actually changed and which format predicted it better; mark spec.md and legacy-design.md Implemented
- [X] T049 Update `CLAUDE.md` (Common Commands: `scripts/release.sh`, `scripts/test_release.sh`; Architecture: `lib/util/app_version.dart`, `tool/release_plan.dart`, watchlist About; logs `release-script-tests-latest.log`, `github-releases-latest.log`), `README.md` and `specs/README.md` (status Implemented)
- [X] T050 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [X] T051 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies; T003 (owner's confirmation) blocks every later phase
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion; proceed in priority order (P1 → P2 → P3).
  US2's script checks (T028–T029, T035) extend `publish` of US1; its app part (T032–T034, T039–T041) and `check`
  (T030, T036, T037, T038) are independent of US1. T015 and T038 wait for the owner's approval. US3 verifies the publication of US1.
- **Documentation and Handoff (Final Phase)**: Depends on all desired user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Tasks marked [P] touch different files and can be done in any order within their phase
- Phase 2: T006–T009 are groups of one test file written together; T012 alongside T006–T011
- US1: T017–T021 are cases of one script test file, written together
- US2: T032, T033, T034 and T039, T040 touch different files; the `.dart` edits of one file stay one per message
  (CLAUDE.md item 6)

### Parallel Example: User Story 2

```text
Together: T032 (test/util/app_version_test.dart), T033 (test/l10n/), T030 (scripts/test_release.sh check cases)
Then:     T039 (lib/util/app_version.dart), T040 (lib/l10n/app_strings.dart first, then both languages)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (with the owner's confirmation)
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 → Test independently → report
3. Add User Story 2 → Test independently → report (includes the protection change, T038, with the owner's approval; T015 already in Phase 2)
4. Add User Story 3 → Test independently → report
5. The first real release happens only after this feature reaches `main` (quickstart.md), never on this branch

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
- No task publishes a real release, comments on a real pull request or changes protection without the owner's yes
