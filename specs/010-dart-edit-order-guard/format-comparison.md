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
| `tool/edit_guard.dart` (new) | yes | yes | yes |
| `dev_config/claude/hooks/pre_edit_guard.sh` (new) | yes | yes | yes |
| `dev_config/claude/hooks/post_edit_analyze.sh` | yes | yes | yes |
| `dev_config/claude/settings.json` | yes | yes | yes |
| `dev_config/vscode/settings.json` | yes | yes | yes |
| `test/tool/edit_guard_test.dart` (new) | yes | yes (tests) | yes (23 tests) |
| `CLAUDE.md` | yes | yes | yes (item 6, hooks paragraph, commands, tree) |
| `specs/architecture.md` | yes | no | yes |
| `tool/transcript.dart` | no (own reader) | not named | no |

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

- Implementation (2026-11-25): 27 tasks in 7 phases; tests 674 → 697 (23 new); `scripts/check.sh` passed after every
  phase; assertion report empty; no package. Measured: pre-edit check 0.23 s on a 6.9 MB transcript (0.26 s through the
  wrapper); post-edit hook 0.17 s on a clean file before and after, 0.18 s → 0.39 s on a file with only an unused import
  (now information instead of a block).
- Deviations: none from the design. Found while testing: with an error in the file the analyzer does not also report an
  unused import, so one expectation of the new wrapper test was wrong and was removed (mixed issues stay covered by the
  verdict unit tests); `post_edit_analyze.sh` finds the project only from `.claude/hooks/` when `CLAUDE_PROJECT_DIR` is
  unset (pre-existing, harmless in the installed form; measurements set the variable).
- Process: the new rule was kept by hand in this feature (one Edit per Dart file per message): one `unused_element`
  in the T002 skeleton (`_usage` before its use), resolved by removing it until the command line used it; no order
  error.

## Verdict

Both formats predicted the same files, and every predicted file changed; Spec Kit additionally named
`specs/architecture.md`. For tooling this small the legacy document was as good at predicting scope; the Spec Kit
documents were the ones that carried the details implementation needed (the transcript line shape, identifying the
current call with or without `tool_use_id`, the information channel, the timing budget) and that `/speckit-analyze`
checked.

Manual validation (T022, 2026-11-25): the owner ran quickstart steps 1–5 and reported them done. In the resumed session the
assistant also observed, with a temporary log in the installed hook (removed afterwards):
- The hook input carries `tool_use_id` (research D1: the input-equality fallback is not needed today, kept for safety).
- Two different Edits of one Dart file in one message: the second was refused with the reason; the same change sent
  alone in the next message was applied (story 1 scenarios 1 and 3).
- When the first call of a batch reaches `PreToolUse`, the batch's `tool_use` lines are not in the transcript yet; by the
  second call both are. The guard only needs the second, so this ordering is sufficient.
- Two identical Edits in one message: the second never reaches the hook, because Claude Code rejects it first
  ("String to replace not found"); nothing is applied twice.
