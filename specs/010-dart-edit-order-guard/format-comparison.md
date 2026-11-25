# Format Comparison: Dart Edit Order Guard and Port Forwarding Cleanup

- Feature: `specs/010-dart-edit-order-guard/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/edit-guard.md`, `quickstart.md`,
  `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats were complete and before `/speckit-implement`. The "Actually changed" column of
> "Implementation Scope" and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Refuse a second edit of one Dart file in one message (FR-001, FR-002) | found (D1: `message.id`, earlier calls only) | found (option B) | Spec Kit says how the current call is found with or without `tool_use_id` |
| Pass on unreadable input, no state (FR-003) | found (D1, D2) | found (flow) | |
| Same file in two spellings (edge case) | found (D3) | missing | |
| Five warnings as information, others block (FR-004) | found (D4, D5 channel) | found (option D) | legacy does not say how the information reaches the assistant |
| Full check unchanged (FR-005) | found (Constitution III note) | found (requirements) | |
| Rule in CLAUDE.md (FR-006) | found (contract) | found | |
| Ports cleared on reload (FR-007) | found (D7, with the scope risk) | found (option F) | only Spec Kit records that the setting's scope could not be confirmed |
| Under 0.5 s (SC-003) | found (D2: tail reading) | missing | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| How "sent together" is detected | transcript `message.id`, earlier `tool_use` lines | conversation record, same message | no | |
| State | none | none (option A rejected) | no | |
| Information channel | `additionalContext` JSON, exit 0 | "show them as information" | detail only | |
| Program layout | `tool/edit_guard.dart` with two modes + wrappers | one guard program + wrapper | no | |
| Ports | `remote.restoreForwardedPorts: false` | same (option F) | no | |

Alternatives considered: Spec Kit 8 decisions (5 with alternatives) vs legacy 7 options in three groups.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `tool/edit_guard.dart` (new) | yes | yes | |
| `dev_config/claude/hooks/pre_edit_guard.sh` (new) | yes | yes | |
| `dev_config/claude/hooks/post_edit_analyze.sh` | yes | yes | |
| `dev_config/claude/settings.json` | yes | yes | |
| `dev_config/vscode/settings.json` | yes | yes | |
| `test/tool/edit_guard_test.dart` (new) | yes | yes (tests) | |
| `CLAUDE.md` | yes | yes | |
| `specs/architecture.md` | yes | no | |
| `tool/transcript.dart` | no (own reader) | not named | |

Diagrams: the legacy flow diagram shows both hooks as one decision path; the Spec Kit documents spread it over the
contract and research D1–D5.

## Effort

- Spec Kit documents: about three times the text of the legacy document.
- Issues found by `/speckit-analyze` (2026-11-25): round 1: 7 findings, 0 CRITICAL, 1 HIGH, 3 MEDIUM, 3 LOW; 6 fixed,
  1 LOW for information only. Round 2: none.
  - HIGH: the analyzer issue fields (`AnalyzerIssue.severity`, `.location`, `.message`, `.code`) were cited only by a
    test task. Fixed: cited in the implementing task T015.
  - MEDIUM: SC-003 ("the post-edit check takes no longer than today") contradicted D4, which starts the verdict program
    when there are issues (fixed: at most 0.5 s more with issues, measured in T016); T013 was marked [P] although it
    edits the same test file as T006 / T007, which also breaks the rule this feature enforces (fixed: no [P] on shared
    files); the sub-agent edge case had no test (fixed: sidechain lines pass, in T006).
  - LOW: "the first edit failed" edge case added to T006; SC-001 handed to the next feature's handoff note (T026); the
    post-edit hook's narrower blocking noted against Constitution III (already justified in the plan, no change).
  - Legacy document: it has neither the timing nor the sub-agent case, and no field-level model, so none of these
    findings would have been caught there.

## Verdict

(Filled in after implementation.)
