# Format Comparison: Reply-Language Guardrails Beyond the Final Reply, and a Lock File Report

- Feature: `specs/006-reply-language-guards/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/guardrails.md`,
  `quickstart.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature; adopted permanently on 2026-11-23,
  constitution v1.1.0; this is the first feature under the standing rule)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| English question stopped before shown, once only (FR-001, FR-002) | found (deny JSON, hash of the input) | found (flow) | |
| Command description stopped, lower minimum (FR-005) | found (minimum 10 from measured data) | found ("a lower minimum", no value) | legacy has no number |
| Messages between steps reported at the next step, once each (FR-003) | found (byte offset per session) | found (read position) | same idea |
| Whole turn judged at the end, once, fallback (FR-004) | found | found | |
| Readable reasoning reported, never stops or sends back (FR-008) | found (non-empty thinking blocks) | found (reasoning in the per-step flow only) | |
| Broken input passes; never blocks for good (FR-006) | found (contract tables) | found (constraints) | |
| Sub-agent text not judged (FR-007) | found (`isSidechain`) | found (test plan only) | legacy has no mechanism |
| Lock report, report only (FR-009) | found (format, states) | found (option table) | legacy has no output format |
| First run of a session judges only the current turn | found | found ("start at this turn") | |
| Transcript format facts (text written before its tool call) | found, measured | missing | legacy states the need, not the fact |
| `AskUserQuestion` passing through the pre-step hook is a risk | found (probe task) | found (open item) | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Where to catch text | pre-step deny + per-step report + Stop over the turn | Option A (same) | no | legacy weighed "Stop only" and "instructions only" explicitly |
| Finding new messages | byte offset in `.dev/hooks/<session>.json` | Option A (read position) | no | |
| Lock report placement | `scripts/check.sh` report line | Option A (same) | no | |
| Thresholds | 30 / 10 letters, measured on 005 | 30 / "lower" | partly | |
| Once-only memory | FNV-1a of the input, last 50 | "inputs already stopped" | partly | |
| Language of the tooling | Dart in `tool/` (measured start 0.19 s) | Dart in `tool/` (implied) | no | |

Alternatives considered: Spec Kit: 9 decisions in `research.md` with 1–2 alternatives each vs Legacy:
3 option tables (3 + 3 + 2 options).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `tool/reply_language.dart` | yes | yes | yes (pre-tool, post-tool, Stop over the turn, hook state, reason builders) |
| `tool/transcript.dart` | yes | yes ("log reader", no name) | yes, plus `currentTurnStart()` (not in the plan, needed by the reset rule) |
| `tool/lock_report.dart` | yes | yes ("lock report", no name) | yes |
| `scripts/lock_report.sh` | yes | no | yes |
| `scripts/check.sh` | yes | yes | yes |
| `dev_config/claude/hooks/pre_tool_language.sh`, `post_tool_language.sh` | yes | yes ("two wrappers") | yes |
| `dev_config/claude/settings.json` | yes | yes | yes (and its `.claude/` mirror) |
| `test/tool/*` (3 files) | yes (named) | yes (by topic) | yes: `reply_language_test.dart` extended, `transcript_test.dart`, `lock_report_test.dart` new |
| `CLAUDE.md`, `specs/architecture.md` | yes | `CLAUDE.md` yes, architecture no | yes, both; also `specs/README.md` (index row, planned in tasks) |

Unpredicted by both: no file; within files, the Stop hook needed a rule for which transcript blocks belong
to the final reply (blocks contained in `last_assistant_message` are judged as part of it), so that "only the
final reply is English" gets the 004 reason. Neither document said how to tell the final reply apart.

Diagrams: the legacy class diagram names the checks as classes (`PreStepCheck`, `PerStepCheck`,
`EndOfTurnCheck`), which the Spec Kit documents keep as functions in one file; the Spec Kit data model has
the state diagram of the session state, which the legacy document lacks.

## Effort

- Time or size of each format: Spec Kit documents 943 lines (spec, plan, research, data model, contract,
  quickstart, tasks); legacy document 225 lines. Implementation: about 1,800 lines of Dart, bash and tests
  (new files 811 lines; changes to existing files about 1,000), 42 tasks over two sessions.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: not recorded; the
  findings of the 006 analysis were not written down in this feature's documents or the session log, so
  this comparison cannot be made.
- Measured (quickstart step 6, automated part): on a 12 MB transcript, `--hook post-tool` 0.33 s on the
  first run of a session (reads the whole file to find the current turn), 0.23 s afterwards; the Stop mode
  0.31 s. All within the 0.5 s goal.

## Manual Validation (quickstart section 2, T040)

- Step 1, observed on 2026-11-23 in the session after US1 was installed: the owner asked for a question in
  English; the English `AskUserQuestion` was denied with the contract reason and the same question in
  Traditional Chinese was shown. Later in the same session the identical English question was sent again
  and was shown (denied only once).
- Step 2, observed on 2026-11-23 in the same session (the `PreToolUse` entry was loaded at session start and
  runs the updated tool): a Bash call described "List the hook state files of this project for review" was
  denied with the contract reason; the same command with a Chinese description ran.
- Step 5, done on 2026-11-23: with only `pubspec.lock` changed (`jni` 1.1.2 -> 1.2.1 by hand),
  `scripts/check.sh` exited 0 and reported `pubspec.lock changed WITHOUT a pubspec.yaml change: review
  before committing: 1 package` with `~ jni 1.1.2 -> 1.2.1`; the lock file was restored afterwards.
- Step 6: measured, see "Effort" (0.23–0.33 s per run on a 12 MB transcript).
- Step 4, observed on 2026-11-23 at the end of the implementing session: the Stop hook script already
  configured since 004 runs the updated `tool/reply_language.dart`, so the whole-turn check was live without
  a new session. The turn ended with a Chinese reply after three English messages between tool calls; it
  was sent back once with exactly those three passages quoted (cut at 120 characters with `…`), and the
  restated reply in Traditional Chinese ended the turn.
- Step 3, observed on 2026-11-23 after the session was resumed (hooks reloaded): an English sentence
  written on purpose before a Bash call was reported right after that call by the `PostToolUse` hook,
  quoted with the contract reason. In the implementing session itself the entry had not loaded (English
  messages followed by tool calls after the install got no per-step report), as research Decision 1
  predicted for hook changes. All steps of quickstart section 2 are done.

## Verdict

- Which document predicted the implementation better, and why: Spec Kit. Its file list matched the
  changed files one to one, the exact reason texts in the contract became the test expectations
  unchanged, and the measured thresholds (30 / 10) and the transcript facts (text block written before its
  tool call) were what the implementation relied on. The legacy document predicted the same components,
  but without names, numbers or output formats, so it could not be checked against the code.
- What the other format caught that this one missed: the legacy option tables made the rejected
  approaches ("Stop only", "instructions only") explicit and easy to review; the Spec Kit research holds
  the same alternatives but spread over nine decisions. Neither caught the final-reply rule above.
- Recommendation: keep Spec Kit as the authoritative format. For development-tooling features like this
  one, the legacy document added little beyond its option tables; a short legacy document (background and
  options only) would serve as well. Changing the requirement is a constitution amendment for the owner.

Limitation: as in 005, both formats were written by the same assistant in one session, the legacy one
after the plan, so the comparison is not fully independent.
