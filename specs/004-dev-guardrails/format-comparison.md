# Format Comparison: Development Guardrails

- Feature: `specs/004-dev-guardrails/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/guardrails.md`,
  `quickstart.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Transition feature: 3 of 3 (Constitution "Transition Period")

> Written after both formats were complete and before `/speckit-implement`; the
> "Implementation Scope" actual column, the effort and the Verdict were filled in after implementation
> (2026-11-21).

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
| `tool/reply_language.dart` | yes | yes | yes (226 lines) |
| `tool/assertion_report.dart` | yes | yes | yes (661 lines) |
| `test/tool/reply_language_test.dart` | yes | yes (test plan, no file name) | yes (21 tests, also runs both hook wrappers) |
| `test/tool/assertion_report_test.dart` | yes | yes (test plan, no file name) | yes (30 tests, 10 in throwaway git repositories) |
| `dev_config/claude/hooks/prompt_language_reminder.sh` | yes | yes | yes |
| `dev_config/claude/hooks/stop_reply_language.sh` | yes | yes | yes (project lookup changed, see Verdict) |
| `dev_config/claude/settings.json` | yes | yes | yes |
| `scripts/assertion_report.sh` | yes | yes | yes |
| `scripts/check.sh` | yes | yes | yes |
| `CLAUDE.md` | yes | yes | yes |
| `specs/architecture.md` | yes | yes | yes |
| `.claude/hooks/*.sh`, `.claude/settings.json` (installed mirror) | implicit (install step in tasks) | implicit | yes (separate commit) |
| `specs/README.md` | yes (Phase 6) | no | yes |

Diagrams: the legacy flow diagrams show both decision sequences in one view, including the order of the
reply checks; Spec Kit has a state diagram of the turn in `data-model.md` but the report algorithm only as
prose in `research.md` Decision 8–9.

## Effort

- Size: Spec Kit documents about 1,020 lines (spec 150, plan 151, research 171, data model 148,
  contract 129, quickstart 69, tasks 206) against 216 lines for the legacy document, about 4.7 times,
  the same ratio as in 003.
- Issues found by `/speckit-analyze`: first round 7 (2 MEDIUM: functions and signatures named only in
  `tasks.md`, not in `data-model.md`; SC-004 verifiable only by reading `check.sh`; 5 LOW: how the
  wrappers find the project, detached `HEAD`, "Chinese character" vs Han ideographs, sub-agents without an
  automated test, unclear wording), second round 2 LOW (D1: two tables describing the report outcomes;
  L1: the legacy report flow lacks the skip pass). The legacy document caught none of the first round in
  substance; L1 is a finding about the legacy document itself: it was not updated after the plan review
  except in its Decision Log.
- Implementation: 27 tasks in 4 commits (US1, the `.claude` mirror, US2, US3) plus documentation;
  9 code, test, script and hook files (+1,900 lines, without the mirror); tests 177 → 228.
- Manual verification: quickstart section 2 (four Stop hook outputs), section 4 (SC-004 end to end,
  report in 0.44 s, `develop` checked in a temporary worktree) and section 5 done. Section 3, run by the
  owner in a new session on 2026-11-21: passed (`/hooks` lists both hooks; an English-only reply was sent
  back once, rewritten in Traditional Chinese, and the turn ended without a second send-back).

## Verdict

- Which document predicted the implementation better, and why: Spec Kit. All 11 predicted files were
  changed and no unpredicted code file appeared; the function and class names of `data-model.md` (after
  analysis finding F1) were implemented unchanged, and the contract fixed the exact reminder line, the
  Stop hook output and the report format the tests assert. The legacy document predicted the same files
  but not their interfaces, and its report flow went stale when the scope grew at plan review (L1).
- What the other format caught that this one missed: before the plan review, the legacy "Open Items"
  raised the skip-marker gap in the same way as the Spec Kit known limitation; neither caught anything the
  other missed after that. Neither format predicted the implementation surprises:
  1. The Stop wrapper's fixed `../..` (copied from `post_edit_analyze.sh`, and written into the contract by
     analysis finding U1) resolves to `dev_config/` where the tests run it; the contract was corrected
     first, then the script walks up to `scripts/_env.sh`.
  2. git aligned a deleted test case with an unrelated added assertion in one hunk, so it is labeled
     `changed`; recorded as a known limitation in `research.md`, the item is still listed.
  3. `tee | head -n 1` in `check.sh` could truncate the report by SIGPIPE; the summary is read from the log.
  4. A null-aware map element needs a newer SDK than the project's constraint.
  5. One edit used `utf8` before its import, so the hook reported an error: the very lapse the US3 rule
     now addresses.
- Recommendation for the end of the transition (third of three features: 002, 003, 004): in all three
  comparisons Spec Kit predicted the implementation better, while the legacy document added value only
  through its diagrams (002, 003) or an open item that Spec Kit also listed (004), at about a fifth of the
  size but also without upkeep after review. Proposed constitution amendment, which needs the owner's
  approval through `/speckit-constitution`:
  1. End the transition period: `legacy-design.md` and `format-comparison.md` are no longer written, and
     their templates in `.specify/templates/overrides/` are removed or kept only as history.
  2. Keep what the legacy format did well: `plan.md` must contain a Mermaid flow diagram for each state
     change or non-trivial algorithm (the candidate from 002 and 003), next to the Design Delta.
  3. Update the "Transition period" paragraph of `CLAUDE.md` accordingly.
