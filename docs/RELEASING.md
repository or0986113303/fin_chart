# Releasing fin_chart

A release is a tag on a merge commit of `main` plus a GitHub release with notes and one APK. It is decided by the
owner after every merge of `develop` into `main`, never by a script. Design: `specs/030-release-tag-versioning/`
(research D1-D9, contract `contracts/release-flow.md`).

## Version rule

`MAJOR.MINOR.PATCH+BUILD`, tagged `vMAJOR.MINOR.PATCH` (for example `v0.2.0`).

- MAJOR stays `0` until the owner declares the app stable.
- A release that brings at least one feature raises MINOR and sets PATCH to `0`.
- A release of bug fixes or documents only raises PATCH.
- BUILD grows by one with every release (it is Android's `versionCode`, which must grow for an update to install).
  It is never chosen by hand.
- The first release starts from the project's `0.1.0+1` and is therefore `0.2.0+2` unless the owner chooses
  another version.
- The owner may choose another version; it is accepted only when it is in the form, greater than the previous
  release and not tagged yet.

The features of a release are the `specs/NNN-slug/` directories added since the previous release (every
directory for the first release). A feature whose row in `specs/README.md` starts with `Bug fix:` is a fix. A
release without a new directory is a documents release (PATCH). A directory without an index row stops the
proposal.

## Where the version lives

Only in the tag. `pubspec.yaml` keeps `version: 0.1.0+1` and is never bumped: bumping it would need another pull
request into the protected `develop` before the owner has decided to release. The release step builds the APK with
`--build-name <MAJOR.MINOR.PATCH> --build-number <BUILD>` (Android version name and code) and
`--dart-define=FIN_CHART_VERSION=<MAJOR.MINOR.PATCH>+<BUILD>`, which the app shows in the watchlist menu's About
dialog. Any other build shows "development build".

## Steps

1. Merge the pull request from `develop` into `main` on GitHub (every required check green).
2. `scripts/release.sh propose <pr>` prints the proposal (version, build, kind, previous release, asset name and the
   notes) and changes nothing.
3. Ask the owner: publish the proposal, publish another version, or no release.
4. Yes: `scripts/release.sh publish <pr> [--version X.Y.Z]`. It builds the APK from the merge commit in a worktree
   under `.dev/release/<tag>/`, checks its version name, version code and signer, creates a draft release with the
   APK, checks the draft, publishes it (GitHub then creates the tag at the merge commit) and records the decision as
   a comment on the pull request. A failure before publishing deletes the draft, so nothing is half published; a
   failure afterwards names the published release.
5. No: `scripts/release.sh decline <pr>` records "no" on the pull request.

A merge without a recorded decision is listed at the start of every assistant session (`scripts/release.sh
pending`). Only the newest pending merge may be published; older ones may only be declined, because their changes
are part of the newer merge. Merges into `main` made before the release script existed are never listed.

`scripts/release.sh check` (the `github-releases` check item) verifies the releases on GitHub on every
`scripts/check.sh`: published, not pre-releases, tags in the form on the first-parent history of `main`, versions
and builds growing, exactly the one APK, notes with the notice below.

## The APK

`fin_chart-v<version>-debug-signed.apk`, a release build signed with the Android debug key
(`android/app/build.gradle.kts`). It is for trying the app only. A later switch to a release key will require
uninstalling it first, because Android refuses an update signed with another key. No web build and no key is ever
attached to a release; the repository is public.
