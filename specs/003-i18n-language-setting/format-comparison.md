# Format Comparison: Localized UI Text and Language Setting

- Feature: `specs/003-i18n-language-setting/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/language-selector.md`, `quickstart.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Transition feature: 2 of 3 (Constitution "Transition Period")

> Written after both formats were complete and before `/speckit-implement`; the
> "Implementation Scope" actual column, Effort and Verdict were filled in after implementation
> (2026-11-21).

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Traditional Chinese default, wording unchanged | found (FR-002, FR-003, SC-002) | found | Spec Kit adds a measurable check against the 81-line baseline |
| English as second language, immediate switch | found (FR-005, US2) | found | |
| Persistence incl. web reload on a chart page | found (FR-006, US2 scenario 3) | found (restart and reload) | Spec Kit names the chart page case explicitly |
| Device language ignored | found (FR-007, US2 scenario 5) | found | |
| Values placed per language | found (FR-008) | implicit (typed parameters) | |
| Not translated: symbols, numbers, abbreviations | found (FR-009) | missing | legacy does not state it |
| Key parity fails the check | found (FR-010) | found (as option rationale) | |
| No CJK in code/tests, allow list removed | found (FR-011, FR-012, SC-001) | found | |
| Errors switch language after display | found (Edge Cases, research Decision 5/6) | found (Impact) | |
| Layout at phone width in English | found (SC-005, quickstart) | found (non-functional) | |
| Guidance update (`CLAUDE.md`, architecture) | found (FR-015) | missing | legacy omits documentation work |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Strings mechanism | hand-written `AppStrings` (research Decision 1) | Option B, same | no | both driven by the gen-l10n spike result |
| Locale for Traditional Chinese | `zh` + script `Hant` (Decision 2) | not covered | yes | legacy misses the Material Simplified/Traditional trap |
| Model labels | resolved in the UI (Decision 4) | same | no | |
| Exception shape | kind + detail + statusCode (Decision 5) | kind + raw detail | no | |
| Validation errors in the sheet | stored as values (Decision 6) | stored as values | no | |
| Storage key | `language`, tag (Decision 7) | same | no | |
| Rebuild path | `ListenableBuilder` around `MaterialApp` (Decision 8) | "FinChartApp rebuilds" | no | Spec Kit states why navigation state survives |
| Selector UI | menu → dialog, keys defined (Decision 9, contract) | menu → choice | partly | legacy has no keys or dialog detail |
| Language check | delete allow list; Dart-aware scan, CJK only in resource string content (Decisions 10, 12) | same (added after the user's review) | no | both formats first proposed a whole-file exclusion; the user's review replaced it in both, so neither format caught that comments in the resource would go unchecked |
| Tests without Chinese | `AppStringsZhHant()` lookups (Decision 11) | same | no | |

Alternatives considered: Spec Kit: 4 options for the mechanism plus alternatives per decision (11
decisions) vs Legacy: 3 options for the mechanism only.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/l10n/app_strings*.dart` (3 new) | yes | yes | yes (about 60 members as inventoried, plus `menuTooltip`) |
| `lib/models/app_language.dart` (new) | yes | yes | yes |
| `lib/app.dart` | yes | yes | yes |
| `lib/state/app_state.dart`, `lib/data/settings_store.dart` | yes | yes | yes |
| `lib/data/market_repository.dart`, `lib/data/binance_repository.dart` | yes | yes | yes |
| `lib/models/pane_order.dart`, `lib/models/cvd_config.dart` | yes | yes | yes |
| `lib/screens/*` (3), `lib/widgets/*` (2) | yes | yes | yes |
| `test/l10n/app_strings_test.dart` (new) | yes | no (tests described, files not named) | yes (21 tests) |
| `test/widget/app_flow_test.dart`, `test/state/app_state_test.dart`, `test/data/binance_repository_test.dart` | yes | partly | yes; also an unpredicted `tapBack()` helper (see Verdict) |
| `scripts/check_language.sh`, `scripts/test_check_language.sh`, `scripts/language_allowlist.txt` | yes | partly (no test script) | yes (12 language check cases; allow list deleted) |
| `tool/language_scan.dart`, `test/tool/language_scan_test.dart` (new) | yes | partly (scanner described, files not named) | yes (25 tests) |
| `CLAUDE.md`, `specs/architecture.md`, `specs/README.md` | yes | no | yes |

Diagrams: the legacy component diagram shows every screen's dependency on `AppStrings` and the delegate
creating both language classes in one picture; the Spec Kit documents list the same in tables. The legacy
flow diagram makes the "unchanged language → no save" branch visible, which the Spec Kit documents state
only in prose (data-model).

## Effort

- Spec Kit: spec, plan, research (11 decisions), data model (text inventory), contract, quickstart:
  roughly 4–5 times the size of the legacy document.
- Legacy: one document, three diagrams, written in a fraction of the time.
- Issues found by `/speckit-analyze`: 15 (1 CRITICAL: the full design confirmation was not recorded;
  3 HIGH: an allow list entry made stale by the task order, two tasks without data-model citations;
  6 MEDIUM; 5 LOW), all fixed before implementation. The legacy document caught one of them in
  substance: its flow diagram shows that an unchanged language is neither notified nor saved (F1);
  it caught none of the coverage gaps (chart-page reload, device locale, no CJK on English pages,
  state kept on switch), and task-order issues cannot appear in it because it has no task list.
- Implementation: 43 tasks in 4 commits (setup and foundation, US1, US2, US3) plus documentation;
  25 code, test and script files changed (+1937 / -387 lines); tests 117 → 177, language check cases
  11 → 12 (rewritten), scanner unit tests 25. Three check failures during implementation, each fixed in
  one round (see Verdict).

## Verdict

- Which document predicted the implementation better, and why: Spec Kit. Every one of the 25 changed
  code, test and script files was named in `plan.md` / `tasks.md`, the text inventory in `data-model.md`
  matched the implemented members one to one (only `menuTooltip` was added, already listed there), and
  the contract keys were used unchanged by the widget tests. The legacy document predicted the `lib/`
  changes equally well but not the test, tool and documentation files.
- What the other format caught that this one missed: the legacy flow diagram made the "unchanged
  language is not saved" branch visible before `/speckit-analyze` asked for it in `tasks.md`.
  Neither format predicted the three implementation surprises: `WidgetTester.pageBack()` finds the back
  button by the English tooltip only, so it fails once Material texts are Traditional Chinese (fixed
  with a `tapBack()` helper using `MaterialLocalizations`); the MACD period range starts at 1, not 2
  (a test assumed `2–999`; now uses `MacdConfig.minPeriod`); and a full-width colon written into
  `plan.md` while fixing the analysis findings was caught by the language check.
- Recommendation for the end of the transition: keep Spec Kit authoritative. As in 002, the legacy
  document's value lies in its diagrams, not in what it predicts; carry that over by requiring a
  Mermaid flow diagram for each state change or non-trivial algorithm in `plan.md` (already a candidate
  from 002). The final decision waits for feature 3 (Constitution "Transition Period").
