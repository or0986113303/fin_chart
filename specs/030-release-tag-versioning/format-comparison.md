# Format Comparison: Release Tags, GitHub Releases and Version Numbers

- Feature: `specs/030-release-tag-versioning/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/release-flow.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement` reaches code; the "Implementation Scope"
> actual column and the Verdict are filled in after implementation (T048).

Note on order: the legacy document was written after `tasks.md` and three `/speckit-analyze` rounds (analysis
finding W1), so its author had read the Spec Kit documents. It was written from `spec.md` without copying `plan.md`,
but it cannot count as an independent prediction the way earlier features' legacy documents did.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Question after every `develop` → `main` merge, never otherwise (FR-001, FR-011) | found (contract R1) | found | same |
| Forgotten decision surfaced later (FR-001) | found (`pending`, SessionStart, R3) | found | same |
| Version rule and first release `0.2.0+2` (FR-004) | found (research D3) | found | same |
| Owner's version refused when bad (FR-006) | found, six reasons incl. `notNewest`, `decided`, `unindexed` | found, three reasons (form, not greater, used) | Spec Kit more complete: the pull request state refusals appear only there |
| Version only in the tag (FR-007, changed) | found (research D2) | found (constraint and option B) | same |
| Notes by number, title, link (FR-008) | found (D5), link from the index row's target | found, link target unspecified | Spec Kit settles 001's `design.md` link |
| Exactly the agreed files, built from the tagged commit (FR-009) | found (D6), with `aapt2` / `apksigner` checks | found, same checks | same |
| Nothing half published (FR-010) | found (D7, draft first) | found (flow) | same |
| App shows its version (FR-007, SC-002) | found (D9, About dialog with licences) | found (About entry) | licences button only in Spec Kit |
| Read-only verification on GitHub (SC-002, Constitution II) | found (`github-releases` item) | found | same |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Who asks | the assistant, CLAUDE.md rule (D1) | the assistant | no | owner's answer Q1 |
| Where the version lives | tag only (D2) | tag only (option B) | no | |
| Source of the changelog | added `specs/NNN-*` directories + index rows (D4) | the same | no | legacy option C (commit messages) rejected for the same reasons as D4's alternatives |
| Atomic publication | draft, verify, publish (D7) | the same | no | |
| Decision record | pull request comment with a marker (D8) | the same | no | |
| Build number source | hidden line in the previous release's body (D7) | the same | no | |
| Release automation place | local script (D1 alternatives: CI rejected) | local script (option A with CI rejected) | no | legacy frames the CI path as part of a stored-version option |

Alternatives considered: Spec Kit: 2–3 per decision in research.md (D1, D2, D4) vs Legacy: 3 whole-design options.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `scripts/release.sh` | yes | yes | yes |
| `scripts/test_release.sh` | yes | yes | yes (120 cases) |
| `tool/release_plan.dart`, `test/tool/release_plan_test.dart` | yes | yes | yes |
| `lib/util/app_version.dart`, `test/util/app_version_test.dart` | yes | yes | yes (`appName` added there too) |
| `lib/app.dart` (`FinChartApp.appVersion`) | yes | yes | yes |
| `lib/screens/watchlist_screen.dart` (About) | yes | yes | yes |
| `lib/l10n/app_strings*.dart` | yes | yes | yes |
| `scripts/check_items.sh`, `scripts/check.sh` | yes | yes | yes |
| `test/consistency/check_items_test.dart` | yes | no | yes |
| `scripts/test_check_report.sh` | yes | no | yes |
| `dev_config/claude/hooks/session_start.sh` (and its `.claude/` mirror) | yes | yes | yes |
| `test/widget/app_flow_test.dart`, `test/l10n/` | yes | yes (as "widget flows") | yes |
| `docs/RELEASING.md`, `pubspec.yaml` comment, CLAUDE.md, README check table | yes | yes | yes |
| README layout (a "releases" script family, required by the consistency test R9) | no | no | yes |
| `.github/workflows/checks.yml` (through `--ci-json`) | yes | no | no: the matrix is generated at run time, so the file is unchanged; `ci/release-script-tests` appears by itself |
| refusal reasons `notRelease`, `apkVersion`, `apkSigner` (data-model.md) | no | no | yes: added during T022 / T024 |
| branch protection | yes (T015, T038) | yes | yes (applied with the owner's approval) |

Diagrams: the legacy flow diagram shows the whole publish path with its refusal branches in one picture, which the
Spec Kit documents spread over research D6–D7 and contract R2. The Spec Kit documents name the consistency tests and
the generated CI matrix that the legacy document misses.

## Effort

- Spec Kit: spec, plan, research (D1–D10), data model, contract, quickstart, 51 tasks, three analysis rounds.
  Legacy: one document of about 200 lines.
- Issues found by `/speckit-analyze` (C1 SC-003 testability, C2 FR-001 guarantee, I1 protection timing, F1 / F2
  field citations): the legacy document does not touch C1, F1 or F2; it reflects C2 and I1 only because it was written
  afterwards.

## Verdict

- Which document predicted the implementation better, and why: Spec Kit. It named every file that changed but the
  README layout line, including the two test files the legacy document missed (`check_items_test.dart`,
  `test_check_report.sh`), and its contract fixed the exact command forms, exit codes and comment texts the script
  tests assert. It over-predicted one file: the workflow is generated from `--ci-json` and needed no edit.
- What the other format caught that this one missed: the legacy flow diagram puts every refusal and failure branch of
  `publish` in one picture, which made the failure cases of T020 and T029 easy to enumerate. Neither format predicted
  the refusals for a pull request that is not a release (`notRelease`) or an APK that does not match (`apkVersion`,
  `apkSigner`), nor the `pipefail` defect found by running `pending` against the real repository (an older merge
  without the script listed last); both were fixed with tests.
- Recommendation: keep both. For tooling features, add to the plan template a line asking for every refusal reason of
  every subcommand, which both formats left incomplete. As noted above, this legacy document was not an independent
  prediction (written after the Spec Kit documents, analysis W1).
