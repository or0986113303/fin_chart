# Data Model: Release Tags, GitHub Releases and Version Numbers (030)

Nothing is stored in the app or in `SharedPreferences`. The data lives in git (tags), on GitHub (releases, pull
request comments) and in the repository (the specification index, `docs/RELEASING.md`).

## ReleaseVersion (`tool/release_plan.dart`, pure)

| Field | Type | Rule |
| --- | --- | --- |
| major | int ≥ 0 | 0 until the owner declares the app stable |
| minor | int ≥ 0 | |
| patch | int ≥ 0 | |

- `parse(String)` accepts `MAJOR.MINOR.PATCH` and `vMAJOR.MINOR.PATCH` (digits only, no leading zeros except `0`,
  no pre-release or metadata part); anything else → null.
- `tag` = `v<major>.<minor>.<patch>`; `text` = `<major>.<minor>.<patch>`; ordered by major, minor, patch.
- `next(ReleaseKind)`: feature → `major.(minor+1).0`; fixesOrDocuments → `major.minor.(patch+1)`.

## ReleaseKind

`feature` (at least one new feature directory whose index row does not start with `Bug fix:`) or `fixesOrDocuments`
(only bug fixes, or no new directory).

## ReleaseFeature

| Field | Type | Source |
| --- | --- | --- |
| directory | String | `specs/NNN-slug` added since the previous release (research D4) |
| number | String | `NNN` |
| content | String | the index row's content column, Markdown kept |
| link | String | the target of the row's link, relative to `specs/` (e.g. `030-release-tag-versioning/spec.md`, `001-spec-kit-integration/design.md`) |
| isFix | bool | content starts with `Bug fix:` |

## ReleaseProposal (output of `propose`)

| Field | Type | Rule |
| --- | --- | --- |
| previous | ReleaseVersion? | newest `v*` tag reachable from the merge commit; null for the first release |
| previousBuild | int | from the previous release's machine line; 1 without a previous release |
| kind | ReleaseKind | from the features |
| version | ReleaseVersion | `previous.next(kind)`, or `0.1.0.next(kind)` for the first release; the owner may override |
| build | int | previousBuild + 1 |
| features | List~ReleaseFeature~ | in number order |
| notes | String | research D5, ending with `<!-- fin_chart-release build=<build> -->` |
| assetName | String | `fin_chart-v<version>-debug-signed.apk` |

## Validation (`validate`)

A version is refused with one reason each, before anything is built or published:

| Reason | When |
| --- | --- |
| `form` | not in the version form |
| `notGreater` | not greater than `previous` |
| `tagged` | its tag exists locally or on GitHub |
| `unindexed` | a new feature directory has no row in `specs/README.md` |
| `notNewest` | the pull request is not the newest merged `develop` → `main` pull request (publish only) |
| `decided` | the pull request already has a decision comment |
| `notRelease` | the pull request is not a merged `develop` → `main` pull request, or its merge commit lacks `scripts/release.sh` (added in implementation, T022) |
| `apkVersion` | the built APK's `versionName` / `versionCode` differ from the release (publish only; added in implementation, T024) |
| `apkSigner` | the built APK is not signed by the Android debug certificate alone (publish only; added in implementation, T024) |

## ReleaseDecision (a pull request comment)

```text
<!-- fin_chart-release-decision -->
Release decision: no
```

or

```text
<!-- fin_chart-release-decision -->
Release decision: v0.2.0 (build 2) https://github.com/<owner>/<repo>/releases/tag/v0.2.0
```

One per merged `develop` → `main` pull request whose merge commit contains `scripts/release.sh`. A pull request
without one is *pending*.

## Release (on GitHub)

| Field | Value |
| --- | --- |
| tag | `v<version>` at the merge commit of `main` (created when the draft is published) |
| title | `fin_chart v<version>` |
| body | the proposal's notes (ReleaseProposal.notes), ending with the build machine line |
| assets | exactly `fin_chart-v<version>-debug-signed.apk` (versionName = version, versionCode = build, signer `CN=Android Debug`) |
| state | published, not a pre-release |

State transitions inside `publish`: *none* → draft (with asset) → verified draft → published + tag; any failure
before *published* → draft deleted → *none*.

## App version (`lib/util/app_version.dart`)

`const String appVersionDefine = String.fromEnvironment('FIN_CHART_VERSION')`: `<version>+<build>` in release builds,
empty otherwise. `AppVersion? parseAppVersion(String)` → an `AppVersion`, or null (empty or unreadable = development
build).

| AppVersion field | Type | Rule |
| --- | --- | --- |
| version | String | `MAJOR.MINOR.PATCH` in the form of ReleaseVersion |
| build | int ≥ 1 | the digits after `+` |

Shown as `0.2.0 (build 2)` through `AppStrings.appVersion(version, build)`, or `AppStrings.developmentBuild`.
