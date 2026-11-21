---

description: "Task list for 004-dev-guardrails"
---

# Tasks: Development Guardrails

**Input**: Design documents from `/specs/004-dev-guardrails/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/guardrails.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. A change that cannot be tested automatically gets a task stating how
it is verified instead.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Development tools in `tool/`, their tests in `test/tool/`, scripts in `scripts/`, Claude Code settings in
  `dev_config/claude/` (see `plan.md` Project Structure); the app (`lib/`) does not change
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)
- Every Edit / Write leaves the Dart file analyzable (US3 rule, applied from the start): each tool file is
  first created as a skeleton whose public API (from `data-model.md`) compiles and throws
  `UnimplementedError`, so the tests written next compile and fail at run time

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass." It is satisfied only by its own run.
- Three failed rounds on the same problem: stop and report to the user.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Dependencies and structure the feature needs

No setup tasks: no new packages (plan Constitution Check IV); `tool/` and `test/tool/` exist.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Models, pure functions and state that every user story depends on

No foundational tasks: the three stories share no code (the reply check and the report are separate tools;
US3 is documentation).

---

## Phase 3: User Story 1 - Replies stay in Traditional Chinese (Priority: P1) 🎯 MVP

**Goal**: a reminder line every turn and a Stop hook that sends an English final reply back once.

**Independent Test**: `scripts/test.sh test/tool/reply_language_test.dart` passes the sample set; quickstart
section 2 gives the expected outputs by hand; quickstart section 3 in a new session.

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T001 [US1] Create the skeleton `tool/reply_language.dart`: file comment (purpose, usage, design links to `specs/004-dev-guardrails/`), the constants `minLatinLetters`, `hanRanges`, `sendBackReason` (data-model.md "Reply check" constants; `sendBackReason` text from contracts/guardrails.md "Stop hook"), `ReplyReason`, `ReplyVerdict` (data-model.md `ReplyVerdict.reason`, `ReplyVerdict.sendBack`, `ReplyVerdict.hanCount`, `ReplyVerdict.latinCount`), and `replyProse()`, `replyVerdict()`, `hookVerdict()`, `stopHookOutput()`, `runReplyLanguage()` (signatures from data-model.md "Reply check" functions) and `main()` with bodies that throw `UnimplementedError` (only `main()` reads stdin and calls `runReplyLanguage`)
- [X] T002 [US1] Write `test/tool/reply_language_test.dart` (English names, no CJK in the file: Chinese samples built with `String.fromCharCodes`):
  - group `replyProse`: fenced blocks (``` and ~~~, unclosed), inline code, link targets, URLs and path-like tokens (`/`, `\`, `_`, `=`, `@`, `::`, dot between word characters) are removed; ordinary words stay (research Decision 4)
  - group `replyVerdict` (SC-001): English paragraph → `english`; Chinese prose with English paths and commands → `chinese`; a Chinese sentence plus a long English error quote → `chinese`; Markdown table of file names with a Chinese heading → `chinese`; code block only → `tooShort`; `Done.` → `tooShort`; empty → `tooShort`; English prose inside a code block only → `tooShort`; full-width punctuation with English prose → `english` (Decision 3); the "Extension Hooks" block alone → `english`; 29 vs 30 Latin letters boundary (`minLatinLetters`)
  - group `hookVerdict` / `stopHookOutput` (contract input table): `stop_hook_active: true` with English → `alreadySentBack`, no output (SC-002); English with `false` or the field missing → block JSON decoding to `{"decision": "block", "reason": sendBackReason}`; Chinese, short, `{}`, `[]`, `not json`, empty stdin, `last_assistant_message: 3` → no output
  - group `runReplyLanguage`: no arguments → hook mode, exit 0; `--file <path>` prints `pass (chinese): han=N latin=N` / `send back (english): ...` with exit 0 / 1; missing file or unknown option → exit 2 (contract "Reply check CLI"); temporary files of the test in a directory from `Directory.systemTemp.createTempSync`, deleted in `tearDown`
  - group `hook wrappers`: `bash dev_config/claude/hooks/prompt_language_reminder.sh` prints exactly the reminder line of contracts/guardrails.md, exit 0; `bash dev_config/claude/hooks/stop_reply_language.sh` with an English sample on stdin prints the block JSON and with `stop_hook_active: true` prints nothing, exit 0 in both cases
- [X] T003 [US1] Run `scripts/test.sh test/tool/reply_language_test.dart` and confirm the new tests fail (UnimplementedError, missing scripts), and only for that reason

### Implementation for User Story 1

- [X] T004 [US1] Implement `replyProse()`, `replyVerdict()`, `hookVerdict()`, `stopHookOutput()` and `runReplyLanguage()` in `tool/reply_language.dart` per research Decisions 3–6 and data-model.md `ReplyReason` (decision order: `unreadable`, `alreadySentBack`, then `chinese` / `tooShort` / `english`); `stopHookOutput()` catches everything and returns `null`
- [X] T005 [P] [US1] Create `dev_config/claude/hooks/prompt_language_reminder.sh` (prints the reminder line, exit 0) and `dev_config/claude/hooks/stop_reply_language.sh` (sources `scripts/_env.sh`, exits 0 without output when `dart` is missing, runs `dart "$PROJECT_DIR/tool/reply_language.dart"` with stdin, always exits 0), as in contracts/guardrails.md; English comments with the purpose and a link to the contract
- [X] T006 [US1] Add the `UserPromptSubmit` and `Stop` entries of contracts/guardrails.md "Hook configuration" to `dev_config/claude/settings.json`
- [X] T007 [US1] Run `scripts/install_dev_config.sh` (review the planned add / update list: only the two new hooks and `settings.json` are expected), then `scripts/install_dev_config.sh -y`; verify `.claude/settings.json` has both entries (quickstart prerequisites)
- [X] T008 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass
- [X] T009 [US1] Manual verification: quickstart section 2 by hand (record the four outputs); quickstart section 3 needs a new session, so ask the owner to run it after this phase and record the result in `format-comparison.md` later (T024) [section 2 done 2026-11-21: all four outputs as expected; section 3 passed in a new session, run by the owner]; the sub-agent edge case (spec: sub-agent reports are not checked) has no automated test because Claude Code fires the settings-level `Stop` hook only for the main agent (research Decision 1); note in the same record whether a sub-agent run in that session was left alone

**Checkpoint**: the Stop hook is installed and active from the next session; report to the user

---

## Phase 4: User Story 2 - Changed and removed test assertions are visible (Priority: P2)

**Goal**: `scripts/check.sh` prints the assertion report (changed, removed, skip added) without changing its result.

**Independent Test**: `scripts/test.sh test/tool/assertion_report_test.dart` passes the throwaway repository
cases; quickstart section 4.

### Tests for User Story 2

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T010 [US2] Create the skeleton `tool/assertion_report.dart`: file comment (purpose, usage, design links), the constants `baseBranch`, `noCompareBranches`, `testDirectory` (data-model.md "Assertion report" constants), `CallKind`, `CallRange` (data-model.md `CallRange.kind`, `CallRange.name`, `CallRange.firstLine`, `CallRange.lastLine`), `TestSourceScan` (`calls`, `skipLines`), `DiffHunk` (`DiffHunk.removed`, `DiffHunk.added`, `DiffHunk.addsLines`), `DiffFile` (`DiffFile.oldPath`, `DiffFile.newPath`, `DiffFile.hunks`, `DiffFile.deleted`), `ChangeKind`, `AssertionChange` (`AssertionChange.kind`, `AssertionChange.call`, `AssertionChange.path`, `AssertionChange.fileDeleted`, `AssertionChange.lines`), and `ReportOutcome` and its subclasses (data-model.md "Report functions"), `scanTestSource()`, `parseUnifiedDiff()`, `findChanges()`, `formatReport()`, `runAssertionReport()` (signatures from data-model.md "Report functions") and `main()` with bodies that throw `UnimplementedError`
- [X] T011 [US2] Write the unit tests in `test/tool/assertion_report_test.dart`:
  - group `scanTestSource` (research Decisions 8 and 11): single-line and multi-line `expect`; `expectLater`, `expectAsync1`; `test`, `testWidgets` and `group` with full ranges; parentheses inside single, double, triple-quoted and raw strings and inside `${ }`; names in comments and strings ignored; `myexpect(`, `expected(`, `foo.test(` ignored; unbalanced call runs to the end; `skipLines` for `skip: true` and `skip :`, not for `skip` in comments, strings, `.skip:` or `skipped:`
  - group `parseUnifiedDiff`: hunk headers with and without counts (`@@ -5 +5 @@`, `@@ -3,0 +4,2 @@`), old and new line numbering, new file (`/dev/null`), deleted file, rename with changes, `\ No newline at end of file` skipped, several files
  - group `findChanges`: changed vs removed by `addsLines`; one item per touched range with all its removed lines; a test case reports only its name line; a changed comment or variable outside ranges → nothing; deleted file → all ranges `removed` with `fileDeleted`; an added `skip:` line inside a test or group → `skipAdded` with the innermost call; `skip: false` → `skip: true` → one `skipAdded`; an added assertion → nothing
  - group `formatReport`: every `ReportOutcome` (data-model.md "Report functions") gives the summary line and block format of contracts/guardrails.md "Report format", ordered by path then line
- [X] T012 [US2] Write the end-to-end tests in `test/tool/assertion_report_test.dart` (group `runAssertionReport`), each in a throwaway git repository from `Directory.systemTemp.createTempSync`, deleted in `tearDown`, git run with `-c user.name=test -c user.email=test@example.invalid`; fixture: a `develop` branch with `test/a_test.dart` and `test/b_test.dart`, then a feature branch:
  - change one assertion, delete another, delete a test case, add a skip marker, add a new assertion, all committed → exactly the changed, removed and skip added items (SC-003)
  - the same kind of change left uncommitted → included (US2 scenario 4)
  - delete `test/b_test.dart` → `removed ... (file deleted)` items (US2 scenario 2)
  - only additions → the "None changed, removed or skipped" line (US2 scenario 3)
  - rename without content change, comment-only change → nothing reported
  - on `develop` and on `main` → "On <branch>: no feature branch to compare." (US2 scenario 6)
  - detached `HEAD` at the feature commit → compared like the feature branch (research Decision 7)
  - repository without `develop` → "No develop branch: cannot find the starting point."
  - `develop` moved on after the fork with an assertion change there → not reported (merge-base)
  - an argument → exit 2; every other case exit 0 (SC-004 at the CLI level)
- [X] T013 [US2] Run `scripts/test.sh test/tool/assertion_report_test.dart` and confirm the new tests fail (UnimplementedError), and only for that reason

### Implementation for User Story 2

- [X] T014 [US2] Implement `scanTestSource()` in `tool/assertion_report.dart` per research Decisions 8 and 11 (comments, strings, raw and triple quotes, `${ }`, identifier boundaries, parenthesis depth, skip tokens)
- [X] T015 [US2] Implement `parseUnifiedDiff()` and `findChanges()` in `tool/assertion_report.dart` per research Decision 9 and data-model.md `DiffHunk`, `DiffFile`, `AssertionChange`
- [X] T016 [US2] Implement `formatReport()` and `runAssertionReport()` in `tool/assertion_report.dart` per research Decision 7 and contracts/guardrails.md "Assertion report CLI" (branch check, `develop` lookup, merge-base, `git diff -M --unified=0 --no-color --no-ext-diff <base> -- test/`, `.dart` files only, old versions with `git show <base>:<path>`, new versions from the working tree, git errors as one line)
- [X] T017 [P] [US2] Create `scripts/assertion_report.sh` per contracts/guardrails.md "Report wrapper" (log `.dev/logs/assertions-latest.log`, always exit 0, `dart` missing message)
- [X] T018 [US2] Change `scripts/check.sh` per contracts/guardrails.md "Full check": run the report after the language check tests, print it, add the `assertions: report only (...)` result line, keep the exit code formula unchanged; update its header comment
- [X] T019 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass
- [X] T020 [US2] Verify quickstart section 4: `time scripts/assertion_report.sh` well under 2 s (SC-005); the temporary `expect` and `skip: true` edits are reported and reverted with `git checkout -- <file>` (check `git status` afterwards); on `develop` the "no feature branch" line; SC-004 end to end: with the temporary `expect` edit still in place, run `scripts/check.sh` once and confirm the result line `assertions: report only (1 changed, removed or skipped ...)` and exit code 0, then revert

**Checkpoint**: every full check and commit shows the report; report to the user

---

## Phase 5: User Story 3 - Working conventions are written down (Priority: P3)

**Goal**: the three rules, each with its reason, in `CLAUDE.md`.

**Independent Test**: quickstart section 5; the language check and the full check pass. Not testable
automatically (documentation); verified by reading (SC-006).

- [X] T021 [US3] Write the three rules of contracts/guardrails.md "Written conventions" into `CLAUDE.md`: analyzable intermediate edits ("Development Workflow" step 6), own check run (step 2), temporary file locations ("Implementation Conventions"), each with its reason
- [X] T022 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass; then verify quickstart section 5

**Checkpoint**: report to the user

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T023 Update `specs/architecture.md` as listed in plan.md Design Delta: the "development checks" subgraph (`tool/reply_language.dart`, `tool/assertion_report.dart`, `scripts/check.sh`, `scripts/assertion_report.sh`) and a Decision Log entry
- [X] T024 Transition period: update `format-comparison.md` (actual column, effort, `/speckit-analyze` findings, the result of quickstart section 3, the Verdict with the recommendation for the end of the transition) and the Decision Log of `legacy-design.md` [quickstart section 3 passed, run by the owner on 2026-11-21]
- [X] T025 Update `CLAUDE.md` for FR-012: the hooks paragraph (reminder and Stop hooks, never blocking), the commands table (`scripts/assertion_report.sh`, `dart tool/reply_language.dart --file <path>`), the logs list (`assertions-latest.log`), the Architecture tree (`tool/`, `test/tool/`); set the 004 row of `specs/README.md` to Implemented
- [X] T026 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch, including that the constitution amendment ending the transition period is the next step (needs the owner's approval, `/speckit-constitution`)
- [X] T027 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup / Foundational**: empty
- **US1 (Phase 3)**, **US2 (Phase 4)**, **US3 (Phase 5)**: independent of each other; done in priority order
  P1 → P2 → P3. T018 changes `scripts/check.sh` and T025 documents it in `CLAUDE.md`; no file conflict
- **Documentation and Handoff (Phase 6)**: after all stories; T024 needs the owner's result of quickstart
  section 3 (T009)

### Within Each User Story

- Skeleton (T001, T010) → tests (T002, T011–T012) → confirm failure (T003, T013) → implementation → check
- US1: T005 can be written while T004 is in progress (different files); T006 → T007 after T005
- US2: T014 → T015 → T016 (same file); T017 in parallel with T014–T016; T018 after T017

### Parallel Opportunities

- T005 alongside T004; T017 alongside T014–T016
- The three story phases could run in parallel by file, but are done in order so each checkpoint is reported

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 3: User Story 1 (no setup or foundational work)
2. **STOP and VALIDATE**: quickstart section 2, report to the user; the hook is active in the next session

### Incremental Delivery

1. US1 → check → report
2. US2 → check → report
3. US3 → check → report
4. Phase 6 → check → handoff note

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Temporary files written by hand go to the session scratchpad or `.dev/` (US3 rule, applied from the start)
