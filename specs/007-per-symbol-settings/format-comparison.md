# Format Comparison: Indicator Settings and Visible Range Remembered per Symbol and Interval

- Feature: `specs/007-per-symbol-settings/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/per-symbol-settings.md`, `quickstart.md`,
  `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats were complete and before `/speckit-implement`. The "Actually changed" column of
> "Implementation Scope", "Manual Validation" and the Verdict were filled in after implementation (2026-11-24).

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| View per symbol + interval, at newest vs by time (FR-001–FR-003) | found (research D5, data-model conversions) | found (flow diagram) | same rules |
| Live behaviour unchanged, view applied once per load (FR-004) | found (contract CandleChart) | found (flow: `follow()`, nothing saved) | same |
| Setup per symbol, isolation, copy on first open (FR-005–FR-007) | found (D2, D8; contract rules) | found (`ensureSetup`) | Spec Kit also explains why the copy must be taken on open, not on first change (US3 scenario 3) |
| Old setup becomes the default without loss (FR-008) | found (D3: absent / unreadable / legacy) | found (data table) | same; Spec Kit separates "absent" and "unreadable" in the store contract |
| Survive restart and reload (FR-009) | found (D6: saved at gesture end because a reload skips `dispose()`) | found (saved at gesture end, no reason given) | Spec Kit records the reason |
| Reset and use as default with confirmation (FR-010, FR-014) | found (D9, D10, keys and dialogs) | found (flow diagram) | both reset every interval of the symbol; legacy leaves it as an open item |
| Corrupt data isolated (FR-012) | found (D4, D11) | found (per-key storage) | same |
| Texts in both languages (FR-013) | found (AppStrings members listed) | found (one line) | Spec Kit names the members |
| 200 charts do not slow start (SC-003) | found (D4, test in `app_state_test.dart`) | found (non-functional requirement only) | only Spec Kit plans a test |
| Notifying from `initState` during a build | found (D8: `openSymbol()` never notifies) | missing | a real pitfall; legacy's `ensureSetup` would need the same rule |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Where the views live | `AppState` (map; `saveView` does not notify) | separate `ChartViewMemory` (plain class) | yes | both avoid rebuilds on save; Spec Kit avoids one more constructor parameter through `FinChartApp`, legacy keeps `AppState` smaller |
| Setup representation | `IndicatorSetup` value class | `IndicatorSetup` value class | no | |
| Symbol in the API | parameter of every mutator, global getters removed | parameter of every mutator | no | |
| Legacy data | read as the default, never migrated or deleted | same | no | |
| Storage keys | `defaultSetup`, `setup.<S>`, `view.<S>.<iv>` | `setupDefault`, `setup:<S>`, `view:<S>:<iv>` | naming only | Spec Kit's names follow the existing camelCase keys |
| View fields | `visible`, `lastTime`, `rightGap` | `candles`, `endTime`, `emptyArea` | naming only | |
| When the view is saved | scale end and each wheel step | same | no | |
| Applying the view | `initialView` on `viewResetCount`; `_manualResets` for a reset | `savedView` on `viewResetCount`; reset handling not detailed | partly | legacy does not say how the open chart returns to the default view after a reset |
| Reset scope | all intervals of the symbol | all intervals (open item) | no | |

Alternatives considered: Spec Kit has 11 decisions, each with alternatives, in research.md; the legacy document has 3
options (A, B, C).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/indicator_setup.dart` (new) | yes | yes | yes (new) |
| `lib/models/remembered_view.dart` / `saved_view.dart` (new) | yes | yes | yes (`remembered_view.dart`, with `ChartKey`) |
| `lib/state/chart_view_memory.dart` (new) | no | yes | no |
| `lib/state/app_state.dart` | yes | yes | yes (the largest change in `lib/`) |
| `lib/data/settings_store.dart` | yes | yes | yes (legacy `save*` removed, setup / view methods added) |
| `lib/widgets/chart_viewport.dart` | yes | yes | yes (`remember()`, `restore()`) |
| `lib/widgets/candle_chart.dart` | yes | yes | yes (`initialView`, `onViewChanged`) |
| `lib/screens/chart_screen.dart` | yes | yes | yes (`openSymbol`, `_saveView`, `_manualResets`) |
| `lib/widgets/indicator_sheet.dart` | yes | yes | yes (`symbol`, `onReset`, two buttons with dialogs) |
| `lib/l10n/app_strings*.dart` | yes | yes | yes (six members) |
| `lib/main.dart`, `lib/app.dart` | no | yes | no |
| `specs/architecture.md`, `CLAUDE.md` | yes | no | yes |
| Tests: `test/models/` (two new files), `test/data/settings_store_test.dart` (new), `app_state_test`, `app_flow_test`, `chart_viewport_test`, `app_strings_test` | yes (quickstart "Automated checks") | partly (test plan names state and flow tests, no store or model files) | yes; 388 → 464 tests; the assertion report lists 97 changed assertions, all call sites moved to the per-symbol API with the same expected values (checked one by one) |

Deviations from the Spec Kit documents during implementation:
- `IndicatorSheet` closes the confirmation dialog first (it returns `true`), then calls `resetSymbol()`, `onReset` and closes
  the sheet. The contract lists "run, then close the dialog and the sheet"; the visible result is the same.
- None in the stored data, the API or the flows.

Diagrams:
- The legacy flow diagram shows the view-restore decision tree in one picture. The Spec Kit documents state it as a table
  of rules.
- The Spec Kit data-model state diagram covers the transitions of a symbol's setup, including "unreadable at the next
  load", which the legacy document has no equivalent of.

## Effort

- Spec Kit documents (plan, research, data model, contract, quickstart): about five times the text of the legacy document.
- Issues found by `/speckit-analyze` (round 1, before implementation): 10 findings, all fixed on 2026-11-23.
  - HIGH: tests written before the classes they use broke the "every edit stays analyzable" rule. Fixed with a skeleton
    task per story and an API-shape task for US2.
  - MEDIUM:
    - a view saved during an interval switch landed under the new interval. Fixed: no saving while loading.
    - `_manualResets` would lint as a non-final field in US1. Fixed: added with its first write in US3.
    - the spec named one chart for the reset, while the design resets every interval. Fixed: spec updated.
    - SC-003 was not measurable. Fixed: under 100 ms for 200 entries, tested.
  - LOW: the `rightGap` rule, untested edge cases, the action name, the numbering order, and a duplicated constant.
  - Legacy document: it caught none of these. It shared the reset-scope question as an open item, and it had no rule on
    saving during a load (the same gap).
- Implementation: 40 tasks in six phases. Process slips, all fixed at once:
  - two API errors interrupted Edits in US2 and left half-written test files; the next Edit completed them;
  - in US3, the private methods of the sheet were added one Edit before the buttons that call them, so the hook reported two
    `unused_element` warnings for one step (against "every Edit leaves the file analyzable").

## Manual Validation

quickstart.md steps 1–9 and "Update from an earlier version" were run on the web by the owner and reported as passed on
2026-11-24 (T035). No findings.

## Verdict

- **File prediction**: Spec Kit predicted the changed files exactly. The legacy document predicted two things that did not
  happen (a separate `ChartViewMemory`, changes in `main.dart` / `app.dart` to pass it down) and missed the documentation
  files.
- **Mechanisms that mattered during implementation**: the reset back to the default view of an open chart (`_manualResets`
  added to `viewResetCount`), the rule not to save a view while a load runs, and `openSymbol()` never notifying (called
  from `initState`). Spec Kit stated all three before coding (the first two only after `/speckit-analyze`); the legacy
  document had none of them.
- **Diagrams**: the legacy flow diagram was the quicker way to see the view-restore decision tree, and it was drawn into
  `architecture.md` in the same shape. The Spec Kit rule tables were what the tests were written against.
- **Conclusion**: for this feature, the Spec Kit documents predicted the actual changes better; the legacy document mainly
  added the overview diagram.
