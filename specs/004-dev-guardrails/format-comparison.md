# Format Comparison: Development Guardrails

- Feature: `specs/004-dev-guardrails/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/guardrails.md`,
  `quickstart.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Transition feature: 3 of 3 (Constitution "Transition Period")

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Reminder every turn (FR-001) | found (contract: exact line) | found | |
| Send back English prose once (FR-002, FR-003) | found (threshold 30, Han ranges, `stop_hook_active`) | found (flow diagram; threshold not quantified) | legacy leaves "enough English letters" open |
| Unreadable input passes (FR-003) | found (input table in contract) | found (flow: "reply text available?") | |
| Decision testable with samples (FR-004) | found | found (test plan) | |
| Report changed / removed with file, line, old content (FR-005) | found (format with examples) | found (flow) | |
| Report never fails the check (FR-006) | found (exit code formula) | found | |
| "None" / "no starting point" messages (FR-007) | found (exact lines) | found (flow, two of three; git failure missing) | |
| Testable without project history (FR-008) | found (temp repositories) | found | |
| Three written rules with reasons (FR-009..011) | found (contract table with locations) | found (option A, no wording) | |
| Hooks installed and documented (FR-012) | found | found (impact) | |
| English files, generated Chinese samples (FR-013) | found | found (constraints) | |
| Multi-line assertion edge case | found (ranges from old file) | found (option B rationale) | |
| Rename without content change | found (`-M`) | found (flow: renames detected) | |
| Sub-agents not checked | found (Stop is main agent only) | missing | |
| Uncommitted deletion of a tracked file | found (working tree diff) | implicit | |
| Added skip markers (added at plan review) | missing before review (known limitation) | found as an open item | the legacy open item and the Spec Kit known limitation raised the same gap; the owner added it to the scope |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Reply check mechanism | Stop hook with `last_assistant_message`, deterministic | Stop hook, deterministic (option B) | no | |
| Language of the logic | Dart in `tool/` | Dart in `tool/` | no | |
| What counts as Chinese | Han ideographs only | "Chinese character" (unspecified) | partly | |
| Loop prevention | `stop_hook_active` | "already sent back in this turn?" (mechanism unspecified) | partly | |
| Report starting point | merge-base with `develop`, working tree | merge-base with `develop`, working tree | no | |
| Assertion detection | ranges in the old file by a scanner | ranges in the old file by a scanner | no | |
| Report tests | Dart end-to-end tests | Dart end-to-end tests | no | |
| Remaining lapses | written rules | written rules (tooling rejected with reasons) | no | legacy records why enforcement was rejected |

Alternatives considered: Spec Kit: 2–3 per decision over 10 decisions in `research.md` vs Legacy: 3 option
tables (3 + 3 + 2 options).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `tool/reply_language.dart` | yes | yes | (after implementation) |
| `tool/assertion_report.dart` | yes | yes | |
| `test/tool/reply_language_test.dart` | yes | yes (test plan, no file name) | |
| `test/tool/assertion_report_test.dart` | yes | yes (test plan, no file name) | |
| `dev_config/claude/hooks/prompt_language_reminder.sh` | yes | yes | |
| `dev_config/claude/hooks/stop_reply_language.sh` | yes | yes | |
| `dev_config/claude/settings.json` | yes | yes | |
| `scripts/assertion_report.sh` | yes | yes | |
| `scripts/check.sh` | yes | yes | |
| `CLAUDE.md` | yes | yes | |
| `specs/architecture.md` | yes | yes | |

Diagrams: the legacy flow diagrams show both decision sequences in one view, including the order of the
reply checks; Spec Kit has a state diagram of the turn in `data-model.md` but the report algorithm only as
prose in `research.md` Decision 8–9.

## Effort

- Time or size of each format: (after implementation)
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: (after `/speckit-analyze`)

## Verdict

(filled in after implementation; this is the last transition feature, so the verdict also proposes the
constitution amendment for the end of the transition)
