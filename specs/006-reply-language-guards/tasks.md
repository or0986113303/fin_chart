---

description: "Task list for 006-reply-language-guards"
---

# Tasks: Reply-Language Guardrails Beyond the Final Reply, and a Lock File Report

**Input**: Design documents from `/specs/006-reply-language-guards/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/guardrails.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. A change that cannot be tested automatically gets a task stating how
it is verified instead.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1–US4)
- Include exact file paths in descriptions

## Path Conventions

- Development tooling: `tool/` (Dart), `dev_config/claude/hooks/` (bash wrappers, installed into
  `.claude/hooks/` by `scripts/install_dev_config.sh`), `scripts/`, tests in `test/tool/`
- `.dart` files are changed only with the Edit/Write tools; every Edit / Write leaves the file analyzable
  (a new file starts as a skeleton whose bodies throw `UnimplementedError`)
- Tests contain no CJK: Han text in fixtures is built at run time (`String.fromCharCode`), as in
  `test/tool/reply_language_test.dart`; transcript fixtures are short synthetic JSONL strings in the
  format of research Decision 2, never real session data

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass." It is satisfied only by its own run.
- Three failed rounds on the same problem: stop and report to the user.

## Phase 1: Setup (probe the hook mechanism)

**Purpose**: confirm research Decisions 1 and 2 before building on them (quickstart section 3)

- [X] T001 Write the probe `.dev/hooks/probe.sh` (appends its stdin, one JSON line, to `.dev/hooks/probe.log`, exits 0) and register it for `PreToolUse` (matcher `AskUserQuestion|Bash`) and `PostToolUse` (no matcher) in `.claude/settings.local.json` (personal file, preserved by the install script; not committed)
- [X] T002 Trigger the probe: run one Bash command and ask the owner one `AskUserQuestion` (in Chinese); if no line appears for a tool, ask the owner to start a new session and repeat; then check in `.dev/hooks/probe.log` that `PreToolUse` fired for `AskUserQuestion` and `Bash` with `session_id`, `transcript_path`, `tool_name`, `tool_input`, and that `PostToolUse` fired after the Bash command, and confirm in the transcript that the message written before that Bash call precedes its `tool_use` line
- [X] T003 Record the probe results in `research.md` Decisions 1 and 2 (confirmed, or the fallback taken and the spec updated), then remove the probe entries from `.claude/settings.local.json` and delete `.dev/hooks/probe.sh` and `probe.log`
- [X] T004 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: transcript reading, the judgment minimum and the per-session state, used by US1, US2 and US4

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T005 [P] Create the skeleton `tool/transcript.dart` with `BlockKind`, `AssistantBlock`, `TranscriptChunk`, `readTranscript()` and `currentTurnTexts()` (data-model.md "Transcript": `AssistantBlock.uuid`, `AssistantBlock.kind`, `AssistantBlock.text`, `TranscriptChunk.blocks`, `TranscriptChunk.endOffset`) throwing `UnimplementedError`
- [X] T006 [P] Write `test/tool/transcript_test.dart` with synthetic JSONL: text and thinking blocks in file order; non-assistant lines (`attachment`, `api-request`, `queue-operation`, `system`) ignored; `isSidechain: true` skipped; empty thinking skipped; reading `from` an offset returns only later blocks and `endOffset` = end of the last complete line; a trailing partial line is not consumed; a non-JSON line is skipped; a missing file returns `null`; `currentTurnTexts` returns the text blocks after the last real user prompt (a `tool_result` user line and an `isMeta` user line do not start a turn)
- [X] T007 [P] Extend `test/tool/reply_language_test.dart`: `replyVerdict(text, minLatin: 10)` sends back a 12-letter English sentence that passes with the default; `minDescriptionLetters == 10`; `--file <path> --min 10` uses the minimum; hook state: load of a missing / corrupt file gives offset 0 and no denied hashes; save and load round-trip; `denied` keeps the last 50; the input hash is stable for reordered JSON keys (data-model.md "Hook state": `HookState.offset`, `HookState.denied`)
- [X] T008 Run `scripts/test.sh test/tool` and confirm the new tests fail only with `UnimplementedError` or the missing parameter
- [X] T009 Implement `tool/transcript.dart` (data-model.md "Transcript": `AssistantBlock.uuid`, `AssistantBlock.kind`, `AssistantBlock.text`, `TranscriptChunk.blocks`, `TranscriptChunk.endOffset`, its rules; research Decision 2)
- [X] T010 Implement in `tool/reply_language.dart`: `replyVerdict(..., {int minLatin = minLatinLetters})`, `minDescriptionLetters = 10` (research Decision 4), `--min` for `--file`, the hook state load / save in `.dev/hooks/<session_id>.json` and the 64-bit FNV-1a hash of `tool_name` + canonical JSON of `tool_input` (data-model.md "Hook state": `HookState.offset`, `HookState.denied`; research Decision 5), all failures treated as pass
- [X] T011 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready

---

## Phase 3: User Story 1 - Questions to the owner are always in Chinese (Priority: P1) 🎯 MVP

**Goal**: an English `AskUserQuestion` is denied once with the rewrite reason (contracts/guardrails.md "Pre-tool check")

**Independent Test**: `--hook pre-tool` with recorded PreToolUse JSON: English question → deny; Chinese
question with English identifiers → nothing; the same English input again → nothing; malformed → nothing

### Tests for User Story 1

- [X] T012 [US1] Extend `test/tool/reply_language_test.dart` with a group `pre-tool`: the contract table rows for `AskUserQuestion` (texts joined: question, header, labels, descriptions; deny JSON with the exact `AskUserQuestion` reason), the once-only rule through the state file in a temporary `.dev/hooks/` directory, other tools pass, `{}` / `not json` / missing `session_id` or `tool_input` pass; a `Bash` input passes for now (US4)
- [X] T013 [US1] Extend the `hook wrappers` group of `test/tool/reply_language_test.dart`: `dev_config/claude/hooks/pre_tool_language.sh` prints the deny JSON for an English question once, nothing for a Chinese one, and exits 0 also when `dart` is missing from `PATH`
- [X] T014 [US1] Run `scripts/test.sh test/tool` and confirm the new tests fail for the expected reason only

### Implementation for User Story 1

- [X] T015 [US1] Implement `--hook pre-tool` for `AskUserQuestion` in `tool/reply_language.dart` (data-model.md "Pre-tool check", minimum `minLatinLetters`; contracts/guardrails.md reason text)
- [X] T016 [US1] Write `dev_config/claude/hooks/pre_tool_language.sh` (project lookup, `_env.sh`, missing `dart` → exit 0, `dart tool/reply_language.dart --hook pre-tool`, always exit 0) and add the `PreToolUse` entry (matcher `AskUserQuestion|Bash`, timeout 10) to `dev_config/claude/settings.json`; mirror with `scripts/install_dev_config.sh -y`
- [X] T017 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: US1 works (manual: quickstart section 2 step 1 in a new session)

---

## Phase 4: User Story 2 - Messages between steps are corrected right away (Priority: P2)

**Goal**: English text (and readable thinking) written since the last step is fed back at the next step;
the Stop hook judges the whole turn (contracts/guardrails.md "Per-step check", "End-of-turn check")

**Independent Test**: `--hook post-tool` and the Stop mode with synthetic transcripts in a temporary
directory

### Tests for User Story 2

- [X] T018 [US2] Extend `test/tool/reply_language_test.dart` with a group `post-tool`: an English text block after the stored offset → block JSON quoting it (120-character cut, newlines as spaces, at most 3 passages); Chinese, short or code-only blocks → nothing; the next call with no new lines → nothing and the stored offset equals the file length; an English non-empty thinking block → block JSON with the `thinking: ` prefix and the extra sentence; empty thinking and sidechain lines → never judged; first run without a state file, an unreadable state file, and a transcript shorter than the stored offset → judged from the start of the current turn only; missing or unreadable transcript → nothing (data-model.md "Hook state": `HookState.offset`)
- [X] T019 [US2] Extend the `hookVerdict and stopHookOutput` group of `test/tool/reply_language_test.dart`: with a readable `transcript_path`, an English message between tool calls and a Chinese final reply → Stop block JSON quoting it (at most 5 passages); only the final reply English → the 004 `sendBackReason`; all Chinese → nothing; thinking blocks never cause a send-back; `stop_hook_active: true` → nothing; unreadable transcript → the 004 behavior on `last_assistant_message` (existing 004 assertions unchanged)
- [X] T020 [US2] Extend the `hook wrappers` group: `dev_config/claude/hooks/post_tool_language.sh` reports an English block once and exits 0 also without `dart`
- [X] T021 [US2] Run `scripts/test.sh test/tool` and confirm the new tests fail for the expected reason only

### Implementation for User Story 2

- [X] T022 [US2] Implement `--hook post-tool` in `tool/reply_language.dart` (data-model.md "Per-step check" flowchart, `HookState.offset`, `TranscriptChunk.endOffset`; research Decisions 2, 5 and 7; contract reason texts)
- [X] T023 [US2] Extend the Stop mode of `tool/reply_language.dart` to judge `currentTurnTexts()` with the fallback (data-model.md "End-of-turn check"; research Decision 3)
- [X] T024 [US2] Write `dev_config/claude/hooks/post_tool_language.sh` (as T016 with `--hook post-tool`) and add the second `PostToolUse` entry without matcher (timeout 10) to `dev_config/claude/settings.json`, keeping the `Edit|Write` entry; mirror with `scripts/install_dev_config.sh -y`
- [X] T025 [US2] Update `CLAUDE.md`: "Response Language" gains the visible-thinking rule (best effort; readable thinking is reported after each step); the hooks paragraph describes the pre-tool, per-step and whole-turn checks instead of "covered only by the reminder" (sub-agent reports stay unchecked)
- [X] T026 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: US1 and US2 work (manual: quickstart section 2 steps 3–4)

---

## Phase 5: User Story 3 - Unintended dependency lock changes are reported (Priority: P3)

**Goal**: `scripts/check.sh` ends with the lock file report (contracts/guardrails.md "Lock file report")

**Independent Test**: throwaway git repositories with committed and working `pubspec.lock` / `pubspec.yaml`

### Tests for User Story 3

- [X] T027 [P] [US3] Create the skeleton `tool/lock_report.dart` with `lockVersions()`, `LockChange`, `lockChanges()` and `runLockReport()` (data-model.md "Lock file report": `LockChange.name`, `LockChange.before`, `LockChange.after`) throwing `UnimplementedError`
- [X] T028 [P] [US3] Write `test/tool/lock_report_test.dart`: `lockVersions` of a small lock text (hosted, sdk and path entries; checksum lines ignored; unparsable text → empty map); `lockChanges` added / removed / changed sorted by name, equal versions omitted; end to end in throwaway git repositories (as `test/tool/assertion_report_test.dart`): no change; `pubspec.lock` changed with `pubspec.yaml` (expected line); without `pubspec.yaml` (review line, `~ jni 1.1.2 -> 1.2.1`); checksum only; no `HEAD`; not a repository; any argument → exit 2; every report outcome exits 0
- [X] T029 [US3] Run `scripts/test.sh test/tool` and confirm the new tests fail with `UnimplementedError` only

### Implementation for User Story 3

- [X] T030 [US3] Implement `tool/lock_report.dart` (data-model.md "Lock file report": `LockChange.name`, `LockChange.before`, `LockChange.after`; research Decision 8; contract format)
- [X] T031 [US3] Write `scripts/lock_report.sh` (runs `dart tool/lock_report.dart`, writes `.dev/logs/lock-latest.log`, always exits 0) and add the report-only line `lock file: report only (...)` to `scripts/check.sh` after the assertion report, without changing its exit code
- [X] T032 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: US3 works (manual: quickstart section 2 step 5)

---

## Phase 6: User Story 4 - Command descriptions in Chinese (Priority: P4)

**Goal**: an English Bash `description` is denied once (contracts/guardrails.md "Pre-tool check")

**Independent Test**: `--hook pre-tool` with Bash inputs

### Tests for User Story 4

- [X] T033 [US4] Extend the `pre-tool` group of `test/tool/reply_language_test.dart` with the contract's Bash rows: `Run the full check again` → deny with the exact Bash reason quoting the description; Han description, `List files` (below `minDescriptionLetters`) and no description → nothing; the same denied Bash input again → nothing
- [X] T034 [US4] Run `scripts/test.sh test/tool` and confirm the new tests fail for the expected reason only

### Implementation for User Story 4

- [X] T035 [US4] Implement the Bash branch of `--hook pre-tool` in `tool/reply_language.dart` (data-model.md "Pre-tool check", `minDescriptionLetters`)
- [X] T036 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: all stories work (manual: quickstart section 2 step 2)

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T037 Update `specs/architecture.md` as listed in plan.md Design Delta: development checks subgraph (pre-tool, per-step, Stop over the turn, lock report), Decision Log
- [X] T038 Dual design documents: update `format-comparison.md` (actual scope, effort, Verdict) and the Decision Log of `legacy-design.md`
- [X] T039 Update `CLAUDE.md`: Common Commands (`scripts/lock_report.sh`, `--hook` modes, `--min`), logs list (`lock-latest.log`), architecture tree (`tool/transcript.dart`, `tool/lock_report.dart`), and `specs/README.md` index row (also noting constitution v1.1.0)
- [X] T040 Manual validation by the owner in a new session after `scripts/install_dev_config.sh -y`: quickstart section 2 steps 1–6 (step 6: hook run time on a long session, plan Performance Goals); record the results in `format-comparison.md`
- [X] T041 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [X] T042 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none; its result can change US1 (fallback) and must be recorded first
- **Foundational (Phase 2)**: after Setup; blocks US1, US2, US4
- **US1 (Phase 3)**: after Phase 2
- **US2 (Phase 4)**: after Phase 2; independent of US1 except the shared files `tool/reply_language.dart`, `reply_language_test.dart` and `dev_config/claude/settings.json` (do them in order)
- **US3 (Phase 5)**: independent of Phases 1–4 (own files); may run any time
- **US4 (Phase 6)**: after US1 (same pre-tool code path and wrapper)
- **Documentation and Handoff (Phase 7)**: after all stories

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Skeletons before tests, pure functions before hook modes, hook modes before wrappers and settings
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Phase 2: T005, T006, T007 (different files)
- T007 (Phase 2) and the US1 / US2 tests share `test/tool/reply_language_test.dart`, so those later tests run in order (no [P])
- US3: T027, T028 in parallel with each other and with US1 / US2 (own files)

### Parallel example (Phase 2)

```text
T005 tool/transcript.dart skeleton   T006 test/tool/transcript_test.dart   T007 reply_language_test.dart (min, state)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1: probe (confirms that a question can be stopped)
2. Phase 2: Foundational
3. Phase 3: US1
4. **STOP and VALIDATE**: in a new session the owner provokes an English question

### Incremental Delivery

1. Probe + Foundational
2. US1 → questions stopped → report
3. US2 → messages and thinking reported, whole turn judged → report
4. US3 → lock report → report
5. US4 → descriptions stopped → report
6. Documentation and handoff

---

## Notes

- [P] tasks = different files, no dependencies
- New hooks take effect only after `scripts/install_dev_config.sh -y` and usually a new session; until
  then the running session is not affected by the work in progress
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
