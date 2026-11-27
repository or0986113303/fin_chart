# Format Comparison: Automated Integration Tests

- Feature: `specs/014-integration-tests/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/integration-run.md`,
  `quickstart.md` (`tasks.md` follows)
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| One command, emulator boot / reuse, summary and log (FR-001–003) | found (contract: options, exit codes) | found | Spec Kit exact |
| Script logic tested with fakes (FR-004) | found (D3) | found | same |
| Merge hook on `develop` / `main` only, not commits (FR-005) | found (D9, contract table) | found (flow diagram) | same |
| Notification wrapper on the device (FR-006) | found (D4 grant, D5 read back, negative control) | found (grant, read back) | Spec Kit adds the negative control |
| Real services through the repositories (FR-007) | found with bounds and negative controls (D7) | found | legacy has no plausibility bounds |
| App against real services (FR-008) | found (D8) | found | same |
| Web run, browser notification permission (FR-009) | found: localhost policy, service worker read back (D6, spike) | open item | legacy leaves the permission open |
| Fail, never pass; not applicable explicit (FR-010) | found (manifest, D2) | found (requirement only) | Spec Kit says how |
| SC-003 deliberate breaks verified automatically | found (negative controls) | missing | legacy tests only that checks "can fail" for notifications |
| The owner's data on the shared emulator | missing → added as D12 after the legacy design | found (open item) | legacy right: the plan would have wiped the owner's emulator data on every merge |
| Two runs at once | missing → added as D13 | found (open item) | legacy right |
| Leftover notifications from failed runs | partly (cancel at the end) → start too | found | legacy right |
| Merge from the VS Code GUI waits | missing → noted in research | found (open item) | no change needed |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Framework | SDK `integration_test` + `flutter_driver` (D1) | same (option A) | no | |
| Entries | one per platform + manifest (D2) | device entry + web entry | no | legacy has no manifest |
| Command | bash script with fake-tool tests (D3) | same | no | |
| Device permission | `pm grant` polled during install (D4) | `pm grant` | partly | Spec Kit says when |
| Browser permission | Chrome policy for localhost (D6) | open | yes | |
| Isolation of the owner's data | `setPrefix('itest.')` (D12, from legacy) | open (AVD or flavor) | — | Spec Kit chose a lighter fix than both legacy options |
| Concurrency | `flock`, wait 20 min (D13, from legacy) | open (lock file?) | — | |

Alternatives considered: Spec Kit 2–3 per decision in research.md (D1–D13) vs Legacy 2–3 for three decisions.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/data/alert_notifier_plugin.dart` | yes | yes | |
| `pubspec.yaml` | yes | yes | |
| `integration_test/**`, `test_driver/integration_test.dart` | yes | yes (entries, groups) | |
| `scripts/integration_test.sh`, `scripts/test_integration_test.sh` | yes | yes | |
| `scripts/test_git_hooks.sh` | yes | yes ("hook tests") | |
| `scripts/check.sh` | yes | yes | |
| `dev_config/git/hooks/pre-commit` | yes | yes | |
| `.specify/memory/constitution.md`, `CLAUDE.md`, `specs/architecture.md`, older quickstarts | yes | yes | |

Diagrams: the legacy component diagram shows the emulator and the debug app as one device, which is how the data
isolation problem became visible; the Spec Kit documents describe the run per step and did not draw the shared
emulator.

## Effort

- Time or size of each format: Spec Kit about 430 lines (spec 175, research 200, plan 170 with structure, data model 45,
  contract 75, quickstart 35) before tasks; legacy about 190 lines.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: round 1 (2026-11-27): 2 CRITICAL,
  1 HIGH, 4 MEDIUM, 3 LOW, all fixed. D1 / D2 (SC-001, SC-005 and SC-002 verified only by recording numbers or editing
  documents, against Constitution 2.0.0 II): now enforced by the script's budget, a 20 s budget in `check.sh` and a
  manifest test; the legacy test plan has the same gap. C1 (no negative control for the live streams and the
  notifier selectors): legacy misses it too. C2 (manifest constraints untested), C3 (no-install not asserted), F1
  (smoke group name outside the manifest), F2 (the owner's Chrome setup blocks every merge after T014; moved to
  T001a), F3, U1, U2: wording and structure. None of them was caught by the legacy design.

- Spike T006 (2026-11-27): `flutter test` uninstalls the app after integration tests by default, which deleted the
  owner's app data on the emulator; restored from the backup taken before the run. Neither format foresaw it: the
  legacy design raised the owner's data on the shared emulator (D12 came from it) but assumed a reinstall, and the
  Spec Kit research assumed `-r` reinstalls (D4). Fixed with `--no-uninstall` and an owner-data guard (exit 7).
  Measured: emulator ready in 10 s (snapshot boot), cold device build + install + smoke test 76 s (Gradle 69 s).

## Verdict

(Filled in after implementation.)

- Which document predicted the implementation better, and why:
- What the other format caught that this one missed: so far the legacy design found four gaps before tasks (data on
  the shared emulator, concurrent runs, leftover notifications, GUI merges); the first would have destroyed owner data.
- Recommendation:
