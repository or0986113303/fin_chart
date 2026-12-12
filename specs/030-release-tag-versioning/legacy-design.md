# Release tags, GitHub releases and version numbers (legacy design format)

- Date: 2026-12-12
- Branch: `030-release-tag-versioning`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from `spec.md` on its own, without
> copying from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

`main` has received `develop` ten times through pull requests, yet none of those merges is tagged, there is no GitHub
release and the app still calls itself `0.1.0+1`. A reader cannot tell which state of `main` is which version or
download a build, and the installed app cannot say what it is.

Goal: every merge of `develop` into `main` ends with one question to the owner, "release this?". A yes gives a tag
on the merge commit and a GitHub release with notes and one debug-signed APK; a no is recorded. The version follows
one written rule, and the app shows the version it was built as.

## Requirements and Constraints

- Functional
  - The question comes after every merged `develop` → `main` pull request and only then (not for merges into
    `develop`, not for other branches into `main`). The assistant asks; the owner decides.
  - A forgotten decision must surface again later (at the start of the next session).
  - Rule: `MAJOR.MINOR.PATCH+BUILD`, MAJOR 0 for now; a feature raises MINOR, fixes or documents raise PATCH, BUILD
    + 1 each release; tag `v<MAJOR.MINOR.PATCH>`; first release `0.2.0+2`.
  - The owner may type another version; a badly formed, not greater or already used version is refused before
    anything is built.
  - Notes list every feature and fix since the previous release once, with number, title and a link to its
    specification. Files: exactly the notes and `fin_chart-v<version>-debug-signed.apk`, built from the tagged
    commit, with the debug-signing warning in the notes.
  - Nothing half published: either tag and release both exist, or the failure says what exists.
  - The app shows its version in an About page, or "development build".
- Non-functional
  - One question, then one command without further input.
  - Every rule testable without GitHub (fakes); the real GitHub verified read-only by a check.
- Constraints
  - `develop` and `main` are protected: no pushes, only pull requests with every check green. A release step must
    not need a new commit on either branch.
  - The repository is public: no key in a release; the APK is signed with the Android debug key.
  - The specification index (`specs/README.md`) and `specs/NNN-slug/` already describe every change; no new
    hand-written changelog.
  - No new package (Constitution IV).

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Version stored in `pubspec.yaml`. Before each `develop` → `main` pull request a small branch bumps it; after the merge a GitHub Actions workflow on a pushed tag builds the APK and publishes the release | The project file always holds the version; builds anywhere show it | An extra pull request (minutes of checks) per release, written before the owner decides; a "no" leaves an unreleased version in the file; CI needs write permissions and builds in the cloud |
| B | Version only in the tag. After the merge, a local script proposes the version from the specification directories added since the previous tag, and on the owner's yes builds the APK from the merge commit with the version passed on the command line, then publishes through a draft release. Decisions are pull request comments | No extra commit or pull request; the decision stays after the merge; the tag is the single source; local tools only | A build not made by the script has no version (shows "development build"); the script needs `gh`, `flutter` and the build tools locally |
| C | A release tool that reads commit messages (conventional commits) and maintains a changelog file | Common practice, automatic | Commit messages here do not follow that convention; new dependency; a changelog file the spec rules out |

**Choice**: Option B, because it is the only one that fits the protected branches without an extra pull request,
keeps the decision after the merge, reuses the existing specification index as the changelog and adds no package.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph assistant["assistant session"]
    Q["release question (CLAUDE.md rule)"]:::new
    SS["SessionStart hook"]:::changed
  end
  subgraph scripts
    RS["scripts/release.sh"]:::new
    RT["scripts/test_release.sh (fakes)"]:::new
    CI["scripts/check_items.sh"]:::changed
    CK["scripts/check.sh"]:::changed
  end
  subgraph tool
    RP["tool/release_plan.dart (rule, notes, validation)"]:::new
  end
  subgraph external
    GH["GitHub: pull requests, releases, tags"]
    FL["flutter build apk"]
    BT["aapt2 / apksigner"]
  end
  subgraph app
    WL["WatchlistScreen menu: About"]:::changed
    AV["app version (compile-time define)"]:::new
    FA["FinChartApp"]:::changed
  end
  Q --> RS
  SS --> RS
  RS --> RP
  RS --> GH
  RS --> FL
  RS --> BT
  RT --> RS
  CI --> RT
  CI --> RS
  CK --> CI
  FA --> WL
  AV --> FA
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  M["develop → main pull request merged"] --> P["release.sh propose: version, build, features, asset name"]
  P --> A{"Owner: release?"}
  A -- no --> D["release.sh decline: comment 'no' on the pull request"]
  A -- "yes / another version" --> V{"version valid and newest pending merge?"}
  V -- no --> R["refused with the reason; nothing built"]
  V -- yes --> B["build APK from the merge commit in a worktree"]
  B --> C{"versionName, versionCode, debug signer as expected?"}
  C -- no --> R2["refused; nothing published"]
  C -- yes --> DR["draft release with the APK"]
  DR --> DV{"draft has exactly the one asset?"}
  DV -- no --> DEL["delete draft; report failure"]
  DV -- yes --> PUB["publish draft → tag created at the merge commit"]
  PUB --> CM["comment the decision with version and link"]
  S["next session starts"] --> PE["release.sh pending"]
  PE --> L{"undecided merges?"}
  L -- yes --> LN["one reminder line each"]
  L -- no --> N["nothing printed"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class ReleaseVersion {
    int major
    int minor
    int patch
    parse(String) ReleaseVersion?
    next(ReleaseKind) ReleaseVersion
    tag String
  }
  class ReleaseKind {
    <<enumeration>>
    feature
    fixesOrDocuments
  }
  class ReleaseFeature {
    String number
    String content
    String link
    bool isFix
  }
  class ReleaseProposal {
    ReleaseVersion? previous
    int build
    ReleaseVersion version
    List~ReleaseFeature~ features
    String notes
    String assetName
  }
  class AppVersion {
    String version
    int build
  }
  class FinChartApp {
    String appVersion
  }
  class WatchlistScreen {
    String appVersion
  }
  ReleaseProposal *-- ReleaseVersion
  ReleaseProposal *-- ReleaseFeature
  ReleaseProposal --> ReleaseKind
  ReleaseVersion ..> ReleaseKind : next()
  FinChartApp ..> WatchlistScreen : passes appVersion
  WatchlistScreen ..> AppVersion : parses for About
```

### Data and persistence

- Nothing new in `SharedPreferences`.
- Git: tags `v<MAJOR.MINOR.PATCH>` on merge commits of `main`.
- GitHub: one release per tag (title `fin_chart v<version>`, notes ending with a hidden line holding the build
  number, so the next release can read it), and one comment per merged `develop` → `main` pull request recording
  the decision (a hidden marker line, then "no" or the version and link).
- `pubspec.yaml` keeps `0.1.0+1` with a comment that the release version lives in the tag.
- App: `--dart-define=FIN_CHART_VERSION=<version>+<build>` at release build time; empty means development build.

## Impact on Existing Code

- New: `scripts/release.sh`, `scripts/test_release.sh`, `tool/release_plan.dart` with its tests,
  `lib/util/app_version.dart` with its tests, `docs/RELEASING.md`.
- Changed: `scripts/check_items.sh` (the script tests item and a read-only GitHub releases item), `scripts/check.sh`
  (GitHub unreachable = not verified for the new item too), the SessionStart hook (pending reminder),
  `lib/app.dart` and `lib/screens/watchlist_screen.dart` (About entry), the three `AppStrings` files (texts),
  `pubspec.yaml` (comment), CLAUDE.md (the release step), README (check table), branch protection (two required
  contexts, owner's approval).
- Compatibility: no stored data changes; earlier merges stay untagged.

## Test Plan

- Unit tests: version parsing and ordering, the next version per kind, features from added directories and index
  rows (bug-fix rows, missing rows), proposal for the first and later releases, notes text, owner's version refusals;
  app version parsing.
- Script tests with fake `gh` / `flutter` / `aapt2` / `apksigner` in throwaway repositories: propose changes nothing;
  decline and pending; publish end to end; each failure point leaves nothing; APK with the wrong version or signer
  refused; the read-only check on consistent and inconsistent fake releases; the SessionStart reminder.
- Widget flows: About entry in the menu, the dialog with the version or "development build", licences, both
  languages.
- Real service: the read-only releases check on every `scripts/check.sh`.

## Open Items

- The owner's confirmation that the version lives only in the tag (spec FR-007 was changed for it).
- Branch protection gains two required contexts: owner's approval before applying.

## Decision Log

Where the implementation differs from this design, and why.

- 2026-12-12: the open items were settled by the owner: the version lives only in the tag (spec Clarifications
  2026-12-12) and branch protection gained `local/release-script-tests`, `ci/release-script-tests` and
  `local/github-releases`.
- Three more refusals than the design lists: a pull request that is not a merged `develop` → `main` merge made after
  the script existed (`notRelease`), and an APK whose version or signer differs (`apkVersion`, `apkSigner`, exit 4
  before any draft).
- The app name `fin_chart` is a constant next to `AppVersion` (`lib/util/app_version.dart`), so the dialog holds no
  string literal.
- `scripts/release.sh pending` on the real repository failed with exit 128: under `pipefail`, the listing loop ended on
  an older merge without the script. Fixed, with a test that lists such a merge last.
