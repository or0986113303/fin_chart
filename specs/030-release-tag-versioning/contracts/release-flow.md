# Contract: Release Flow (030)

## R1. The question (CLAUDE.md "Releases")

Right after the assistant merges a pull request from `develop` into `main` (`gh pr merge --merge`), it runs
`scripts/release.sh propose <pr>` and asks the owner with `AskUserQuestion`: publish the proposed version, publish
another version (the owner types it), or no release. It shows version, build, kind, the feature list and the asset
name. Yes → `scripts/release.sh publish <pr> [--version X.Y.Z]`; no → `scripts/release.sh decline <pr>`.
No other merge raises the question. Merges into `develop` never do.

## R2. `scripts/release.sh`

Every subcommand prints English and exits 0 on success. Exit codes: 1 `check` found differences, 2 usage, 3 GitHub
could not be reached (as `scripts/github_protection.sh --check`), 4 refused (reason of data-model "Validation" printed
as `refused: <reason>: <detail>`), 5 GitHub or build failure after something was started (what exists is printed),
7 missing tool (`gh`, `flutter`, `aapt2`, `apksigner`).

| Subcommand | Effect | Side effects |
| --- | --- | --- |
| `propose <pr> [--version X.Y.Z]` | prints the proposal (data-model ReleaseProposal) or the refusal | none |
| `publish <pr> [--version X.Y.Z]` | validates, builds the APK from the merge commit in `.dev/release/<tag>/`, checks it (research D6), publishes (research D7), comments the decision | draft → release + tag; comment |
| `decline <pr>` | comments `Release decision: no` | comment |
| `pending` | lists pending pull requests, newest first: `pending: #<n> merged <date> <sha>` | none |
| `check` | the read-only verification of research D8; `github-releases: ok (<n> releases)` or the failures | none |

Rules:
- R2.1 `publish` refuses unless the pull request is merged, from `develop` into `main`, the newest such merged pull
  request, and pending.
- R2.2 The APK is built from the merge commit, never from the working tree; the worktree is removed afterwards.
- R2.3 A failure before the release is published leaves no release, draft or tag.
- R2.4 `publish` never pushes to a branch, never changes protection and never uses `--no-verify`.
- R2.5 `decline` refuses a pull request that is not pending.

## R3. SessionStart reminder

`dev_config/claude/hooks/session_start.sh` runs `scripts/release.sh pending` with a 10 s limit and prints, when there
are any, `Release decision pending for #<n> (merged <date>): ask the owner (CLAUDE.md "Releases").` Nothing when there
are none or GitHub is unreachable.

## R4. Check item `github-releases`

`scripts/check_items.sh`: `github-releases|local|local|code|capture|github-releases-latest.log|bash scripts/release.sh check`;
`scripts/check.sh` treats its exit 3 as "not verified" exactly like `github-settings` (the special case names both
items). Its script tests run in the new item
`release-script-tests` (`bash scripts/test_release.sh`, both, code) with fake `gh`, `flutter`, `aapt2`, `apksigner` in
throwaway repositories.

## R5. About dialog

The watchlist app bar menu has `menu-about` after the language entry. It opens Material's about dialog
(`about-dialog`) with the application name `fin_chart`, the version line `AppStrings.appVersion(version, build)` or
`AppStrings.developmentBuild`, and the licences button. Both languages.
