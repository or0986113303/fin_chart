# Research: Release Tags, GitHub Releases and Version Numbers (030)

## D1. Who asks, who acts

**Decision**: the assistant that merges a `develop` → `main` pull request asks the owner right after the merge (the
`AskUserQuestion` of CLAUDE.md "Releases", with the proposal of `scripts/release.sh propose`); on a yes it runs
`scripts/release.sh publish`, on a no `scripts/release.sh decline`. The script never decides by itself. A forgotten
question is surfaced by the SessionStart hook through `scripts/release.sh pending`.

**Rationale**: owner's answer Q1 = A. The question cannot be tested (it is the assistant's behaviour), so everything
around it is: the proposal, the refusals, the publication, the record and the reminder are script behaviour with
script tests.

**Alternatives**: a script that asks interactively (rejected by the owner, Q1 B: nothing reminds); a GitHub workflow
creating a draft release (Q1 C: needs write permissions in CI and builds the APK there).

## D2. Where the version lives

**Decision**: the version lives in the tag only. `scripts/release.sh` builds the APK with
`--build-name <MAJOR.MINOR.PATCH> --build-number <BUILD>` (Android version name and code) and
`--dart-define=FIN_CHART_VERSION=<MAJOR.MINOR.PATCH>+<BUILD>` (what the app shows). Builds made any other way show
"development build". `pubspec.yaml` keeps `version: 0.1.0+1` with a comment pointing at the rule and is never bumped.

**Rationale**: `develop` and `main` accept changes only through pull requests with every check green (Constitution,
Development Workflow; several minutes, the integration tests included). Bumping `pubspec.yaml` would need one more
branch and pull request into `develop` before every release, before the owner has even decided whether to release
(the question comes after the merge, D1). Taking the version from the tag at build time keeps the decision after the
merge and makes the tag the single source; the release check (D8) and the built APK (D6) prove that tag, release and
app agree. This changes the spec's FR-007 and User Story 2 scenario 4 (updated with this reason).

**Alternatives**: bump `pubspec.yaml` on `develop` before the release pull request (an extra pull request per
release and a version written before the decision; a "no" leaves a version that was never released); bump it on
`main` after the merge (protected, and `develop` would differ from `main` by more than merge commits, 020 D8).

## D3. The version rule

**Decision** (owner Q2 = A): `MAJOR.MINOR.PATCH+BUILD`, MAJOR 0 until the owner declares the app stable; a release that
brings at least one feature raises MINOR and sets PATCH to 0; a release of bug fixes or documents only raises PATCH;
BUILD = previous BUILD + 1 (the first release has BUILD 2, after the stored `0.1.0+1`); tag `v<MAJOR.MINOR.PATCH>`.
The owner may give another version; it is accepted only when it is in the form, greater than the previous release
(by MAJOR, MINOR, PATCH) and not tagged yet. BUILD is never chosen by hand. The previous release is the newest `v*`
tag reachable from the merge commit; the previous BUILD is read from its release (D7) or 1 when there is none.
The rule is written in `docs/RELEASING.md`.

**Rationale**: semantic versions are what Android (`versionName`) and readers expect; BUILD feeds Android's
`versionCode`, which must grow for an update to install over the previous one.

## D4. Features and fixes of a release

**Decision**: the features of a release are the `specs/NNN-slug/` directories present in the merge commit's tree and
absent from the previous release's tree (all of them for the first release). A feature is a bug fix when its row
in `specs/README.md` starts its content with `Bug fix:` (the existing convention of 015, 016, 019). No new feature
directory → documents only → PATCH. A directory without a row in `specs/README.md` stops the proposal (the index must
be complete; CLAUDE.md "Documents").

**Rationale**: every change goes through `/speckit-specify` and gets a directory and an index row, so the specification
tree is a complete, already maintained changelog; no new hand-written file (spec assumption).

**Alternatives**: merge commit subjects (`Merge pull request #N from owner/NNN-slug`; earlier merges were
`Merge branch 'NNN-...'`, so two formats, and a branch name says nothing about fixes); a CHANGELOG.md (new
hand-written file, rejected by the spec's assumption).

## D5. Release notes

**Decision**: English (the repository language): title `fin_chart v<version>`; a line with version and build; a
"Features" and a "Bug fixes" list, each entry `NNN-slug: <content of the index row>` linked to the target of the
feature's link in `specs/README.md` at the tag, `https://github.com/<owner>/<repo>/blob/v<version>/specs/<target>`
(usually `NNN-slug/spec.md`; `001-spec-kit-integration/design.md` for the legacy-format 001); an "Android APK" section saying the APK is
signed with the debug key, for trying the app only, and that the switch to a release key will require uninstalling it
first. `<owner>/<repo>` comes from `gh repo view` at run time. Generated by `tool/release_plan.dart` (pure, tested).

## D6. The APK

**Decision** (owner Q3 = B): built from the merge commit in a clean worktree under `.dev/release/<tag>/` with
`flutter build apk --release` (the `release` build type is signed with the debug key, `android/app/build.gradle.kts`),
the version arguments of D2; renamed `fin_chart-v<version>-debug-signed.apk`. Before publishing, the script verifies
with the SDK's `aapt2 dump badging` that `versionName` / `versionCode` equal the release, and with `apksigner verify
--print-certs` that the signer is the Android debug certificate (`CN=Android Debug`), so the file name stays true.

**Rationale**: a release build (not `--debug`) is what users should try; the checks make FR-009 and SC-004 testable
on the real artefact.

## D7. Publishing without half results

**Decision**: `gh release create <tag> --draft --target <merge sha> --title ... --notes-file ... <apk>`; then
`gh release view --json assets,tagName,isDraft` must list exactly the one asset with the expected name and size; then
`gh release edit <tag> --draft=false`, which creates the tag on GitHub at the merge commit; then `git fetch --tags`.
On any failure before the final edit the draft is deleted (`gh release delete <tag> --yes`) and nothing exists;
a failure of the final edit or later is reported with what exists. The release body ends with a machine line
`<!-- fin_chart-release build=<BUILD> -->` (D3).

**Rationale**: `gh release create` with assets is not atomic (its help says so); a draft has no tag until it is
published, so a deleted draft leaves nothing behind (FR-010).

## D8. Recording the decision, reminders and the real-service check

**Decision**: every decision is a comment on the merged pull request, first line
`<!-- fin_chart-release-decision -->`, then `Release decision: no` or `Release decision: v<version> (build <BUILD>)`
with the release link. `scripts/release.sh pending` lists merged `develop` → `main` pull requests whose merge commit
contains `scripts/release.sh` (so the ten earlier merges never count) and that lack a decision comment; only the newest
may be published, older ones may only be declined (spec edge case). The SessionStart hook runs it (10 s limit; silent
when GitHub is unreachable) and prints one line per pending merge. `scripts/release.sh check` (new check item
`github-releases`, local, like `github-settings`) verifies on GitHub, read only: every `v*` release is published, its
tag is in the version form and points at a first-parent commit of `main`, versions and builds grow in release order,
it has exactly the one expected asset and its notes carry the APK notice; GitHub unreachable → exit 3, which
`scripts/check.sh` reports as "not verified" exactly as for `github-settings`.

**Rationale**: SC-001 needs a durable record that is readable later; the pull request is where the merge is, and a
comment needs no commit on a protected branch. Constitution II asks for script tests with fake tools plus automated
verification against the real service.

## D9. Showing the version in the app

**Decision**: the watchlist app bar menu (where the language entry is) gains "About" (`menu-about`), opening
Material's about dialog with the name `fin_chart`, the version (`0.2.0 (build 2)`) or "development build", and its
"View licences" button (which also makes the web3icons notice of 017 reachable from the UI). The version comes from
`String.fromEnvironment('FIN_CHART_VERSION')` through `FinChartApp(appVersion:)` so widget tests inject it.

**Rationale**: there is no about or licence entry in the app today (`addAppLicenses()` only registers the notice);
the menu is the place of app-wide settings. No package (`package_info_plus` would read the platform's version but adds
a dependency and a wrapper; the define is enough because only release builds have a version, D2).

## D10. Dependencies

None added (Constitution IV): `gh`, `git`, `flutter` and the Android SDK build-tools are already required by the
existing scripts; `aapt2` and `apksigner` come with build-tools 36.0.0.
