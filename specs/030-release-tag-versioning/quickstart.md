# Quickstart: Release Tags, GitHub Releases and Version Numbers (030)

Every behaviour below is covered by automated tests; this guide supplements them (Constitution II).
The rule is in `docs/RELEASING.md`, the commands in [contracts/release-flow.md](contracts/release-flow.md), the data in
[data-model.md](data-model.md).

## Automated verification

| What | Command | Expected |
| --- | --- | --- |
| Version rule, proposal, notes, refusals (pure) | `scripts/test.sh test/tool/release_plan_test.dart` | all pass |
| About dialog with a version and as a development build, both languages | `scripts/test.sh test/widget/app_flow_test.dart` | all pass |
| `scripts/release.sh` with fake `gh` / `flutter` / `aapt2` / `apksigner` (propose, publish, decline, pending, check, every refusal, a failure at each publish step leaving nothing) | `scripts/test_release.sh` | all pass |
| Releases on the real GitHub are consistent | `scripts/release.sh check` (item `github-releases`) | `github-releases: ok (<n> releases)`; before the first release `ok (0 releases)` |
| Everything | `scripts/check.sh` | every item passes |

## The first release (after this feature reaches `main`)

1. Merge the release pull request `develop` → `main` on GitHub (`gh pr merge <pr> --merge`) once every required check
   is green.
2. `scripts/release.sh propose <pr>` prints version `0.2.0`, build `2`, kind `feature`, the features `001` … `030`
   and the asset `fin_chart-v0.2.0-debug-signed.apk`. The assistant asks the owner.
3. On a yes: `scripts/release.sh publish <pr>` builds the APK from the merge commit (several minutes), checks its
   version and signer, and publishes. Expected: `https://github.com/<owner>/<repo>/releases/tag/v0.2.0` with the notes
   and the one APK; `git tag --list 'v*'` shows `v0.2.0` after `git fetch --tags`; the pull request has the decision
   comment.
4. Install the APK on the emulator or a phone (`adb install`), open the watchlist menu → About: it shows
   `0.2.0 (build 2)`. A build from `flutter run` shows "development build".
5. `scripts/release.sh pending` prints nothing.

On a no: `scripts/release.sh decline <pr>`; the pull request has the comment, no tag or release exists.
