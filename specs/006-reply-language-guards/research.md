# Research: Reply-Language Guardrails Beyond the Final Reply, and a Lock File Report

**Feature**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md) | **Date**: 2026-11-23

Each decision lists what was chosen, why, and the alternatives considered. Facts marked "measured" come
from this repository and the 005 session transcript
(`~/.claude/projects/-mnt-e-SW-Code-flutter-fin-chart/3aa95772-....jsonl`, 7.7 MB, Claude Code 2.1.330).

## Decision 1: stopping a question or a command — `PreToolUse` with `permissionDecision: "deny"`

- **Decision**: a `PreToolUse` hook with matcher `AskUserQuestion|Bash` reads `tool_name` and `tool_input`
  from the hook JSON on stdin; when the texts fail the judgment, it prints
  `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"<reason>"}}`
  and exits 0. Claude Code then does not run the tool and shows the reason to the assistant.
- **Rationale**: the only point where a question or a command can be stopped before the owner sees it
  (spec US1, US4). The deny reason is fed back to the assistant, which then resubmits.
- **Probe (T001–T003, 2026-11-23, Claude Code 2.1.330)**: confirmed. `PreToolUse` fired for both
  `AskUserQuestion` (`tool_input.questions`) and `Bash` (`tool_input.command`, `tool_input.description`)
  with `session_id`, `transcript_path`, `tool_name`, `tool_input`, `tool_use_id`, `cwd`; hook changes in
  `.claude/settings*.json` took effect only after the session was reopened. No fallback needed.
- **Alternatives considered**: exit code 2 with the reason on stderr (also blocks, but the JSON form names
  the event explicitly and leaves stdout parsing uniform with the Stop hook); a `PostToolUse` report only
  (the owner would already have seen the English question).

## Decision 2: messages between steps — `PostToolUse` reading the transcript incrementally

- **Decision**: a `PostToolUse` hook without matcher (all tools) reads the transcript at `transcript_path`
  from the byte offset stored for the session (Decision 5), judges every new assistant `text` block, and
  when one fails prints `{"decision":"block","reason":"<reason with the quoted passage>"}`; the tool has
  already run, so this only feeds the reason back to the assistant.
- **Measured**: the transcript stores each content block of an assistant message as its own line
  (`type: "assistant"`, one block in `message.content`), chained by `parentUuid`; a `text` block is
  written **before** the `tool_use` block that follows it, and the `tool_result` (`type: "user"`) after the
  tool ran. So the message written before a step is in the transcript when that step's `PostToolUse` runs
  (spec assumption verified). Probe (T002): the text block before a probed Bash call was written at
  04:08:22.538Z, its `tool_use` at 23.345Z and the `tool_result` at 23.662Z; `PostToolUse` (which carries
  `tool_response` and `duration_ms`) runs after the tool, so the text is in the file by then. Other line types (`attachment`, `api-request`, `api-request-blob`,
  `queue-operation`, `system`, ...) are ignored; `isSidechain: true` lines (sub-agents) are skipped
  (spec FR-007).
- **Rationale**: incremental reading keeps the cost independent of the transcript size (7.7 MB after
  one long session); a lapse is reported at the next step (spec SC-002).
- **Alternatives considered**: reading the whole transcript at every step (seconds per tool call on long
  sessions); `PreToolUse` for messages (the message is already shown when the next tool is requested, so
  stopping the tool gains nothing and costs a retry).

## Decision 3: end of turn — the Stop hook judges every text of the turn

- **Decision**: the Stop hook (004, `tool/reply_language.dart`) gains a transcript mode: it collects the
  non-sidechain assistant `text` blocks after the last real user prompt (a `type: "user"` line that is not
  a `tool_result` and not `isMeta`), judges each, and when any fails sends the turn back once with a reason
  that quotes the failing passages (each shortened to 120 characters, at most 5). `stop_hook_active: true`
  still ends the turn (once only, 004). When the transcript cannot be read, it falls back to the 004
  behavior on `last_assistant_message`.
- **Rationale**: covers messages written without any following tool call (the final reply and texts
  between the last tool and the reply) and lapses the per-step check reported but the assistant did not
  restate (spec FR-004, SC-003).
- **Alternatives considered**: a separate Stop hook (two Stop hooks would both send back; one decision is
  clearer); only the per-step check (the last messages of a turn have no following step).

## Decision 4: judgment and thresholds

- **Decision**: reuse `judge()` of `tool/reply_language.dart` (prose = text without fenced and inline code,
  URLs, paths and identifiers; send back when it has no Han ideograph and at least N Latin letters) with:
  messages and replies N = 30 (004, unchanged); a question with choices judged on all its texts joined
  (question, header, labels, descriptions), N = 30; a command description N = 10.
- **Measured**: in the 005 transcript, 204 Bash descriptions, 125 English; their Latin letter counts are
  mostly 15–45 (one below 10). With N = 30 only 54 of the 125 would be caught; with N = 10, 124.
  Question headers and labels are one or two words, so they are joined with the question text rather than
  judged alone.
- **Rationale**: one rule for every text; only the minimum length differs with the text's typical length.
- **Alternatives considered**: N = 30 for descriptions (misses most English descriptions); judging each
  option label alone (one-word labels never reach any useful minimum).

## Decision 5: "only once" — a per-session state file

- **Decision**: `.dev/hooks/<session_id>.json` holds `{"offset": <bytes of the transcript already judged by
  PostToolUse>, "denied": [<FNV-1a 64-bit hex of denied tool inputs>, ...]}` (`denied` keeps the last 50). The
  `PreToolUse` check passes an input whose hash is already in `denied` (spec FR-002); the `PostToolUse`
  check starts at `offset` and stores the new end; when the transcript is shorter than `offset` (a new
  file), or the state is missing or unreadable, it starts at the beginning of the current turn, so earlier
  turns are never reported (data-model.md "Hook state", reset rule). Any read or write failure means pass (spec FR-006).
- **Rationale**: `.dev/` is git-ignored and already holds session data; one small file per session needs
  no cleanup logic beyond what `.dev/` already has.
- **Alternatives considered**: environment variables (hooks run as separate processes, nothing persists);
  marking the transcript (not ours to write).

## Decision 6: implementation language and placement

- **Decision**: the logic stays in Dart under `tool/` (`tool/reply_language.dart` extended,
  `tool/lock_report.dart` new), with thin bash wrappers in `dev_config/claude/hooks/`
  (`pre_tool_language.sh`, `post_tool_language.sh`; the existing `stop_reply_language.sh` unchanged), as in
  004; unit tests in `test/tool/`.
- **Measured**: `dart tool/reply_language.dart` takes 0.18–0.20 s per run, acceptable for a hook on every
  tool call.
- **Alternatives considered**: Python (fast too, but a second language for the same rule and tests outside
  `flutter test`); a compiled executable (a build artifact to keep in step).

## Decision 7: visible thinking — transcript blocks exist (adopted by the owner on 2026-11-23)

- **Measured**: the 005 transcript has 232 `thinking` blocks; 189 are empty (redacted) and 43 have text;
  8 of those have no Han ideograph. So thinking text is often, but not always, readable.
- **Decision** (owner, 2026-11-23; spec FR-008 updated): the `PostToolUse` check also judges non-empty
  `thinking` blocks (N = 30) and reports a failing one like a message, but never in the Stop hook (a turn
  cannot rewrite its thinking) and never by stopping a tool. Hidden (empty) thinking is not judged, so the
  `CLAUDE.md` rule stays best effort for it.
- **Alternatives considered**: rule only (spec as written; no mechanism, as in 005 where it failed).

## Decision 8: lock file report — compare the committed and the working `pubspec.lock`

- **Decision**: `tool/lock_report.dart` reads `git show HEAD:pubspec.lock` and the working tree's
  `pubspec.lock`, extracts `name → version` from the `packages:` section (lines `  <name>:` followed by
  `    version: "<v>"`), and lists added, removed and changed packages; it states whether `pubspec.yaml`
  differs from `HEAD` (`git diff --quiet HEAD -- pubspec.yaml`). `scripts/lock_report.sh` runs it and writes
  `.dev/logs/lock-latest.log`; `scripts/check.sh` prints it after the assertion report with a report-only
  result line (exit code ignored, spec FR-009). Checksum-only changes are not listed.
- **Rationale**: the pre-commit hook runs `scripts/check.sh` on the working tree, which includes the
  staged changes, so comparing with `HEAD` covers the commit being made; parsing the fixed lock layout
  needs no YAML package (Constitution IV).
- **Alternatives considered**: `package:yaml` (a transitive dependency only; importing it from `tool/`
  would need a new direct dependency); a git hook of its own (two places that run before a commit).

## Decision 9: texts of the feedback

- **Decision**: every reason is English (it is read by the assistant; CLAUDE.md: script output is English)
  and says what failed, quotes it (shortened), and what to do: ask again / describe again / restate in
  Traditional Chinese, keeping code, commands, paths and identifiers as they are. Exact texts in the
  contract.
