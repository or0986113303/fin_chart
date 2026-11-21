# Feature Specification: Development Guardrails

**Feature Branch**: `004-dev-guardrails`

**Created**: 2026-11-21

**Status**: Draft

**Input**: User description: "Improve the six lapses found in the review at the end of feature 003: replies to the user drifted into English in a long session; a test assertion was made slightly less strict without telling the user; deleted assertions were only traceable through memory; a check task was satisfied by an earlier run instead of its own; edits left files in a broken intermediate state and the analyzer warnings were passed over; a temporary file was written outside the session scratchpad. Agreed approach: a per-turn reminder and an end-of-reply check for the reply language, a report of changed and removed test assertions in the full check, and written conventions for the rest."

## User Scenarios & Testing *(mandatory)*

The users of this feature are the project owner, who reads the replies and reviews the work, and
Claude Code, the assistant that does the work in the repository. The app itself does not change.

### User Story 1 - Replies stay in Traditional Chinese (Priority: P1)

The project owner works with the assistant in a long session full of English code, commit messages and
tool output. Every reply the assistant gives still comes in Traditional Chinese, as the project rules
require. Each new message from the owner carries a short reminder of the rule into the assistant's
context, and before a reply is handed over it is checked: a reply that is clearly written in English is
sent back once to be rewritten in Traditional Chinese.

**Why this priority**: it is the lapse that happened in front of the user and the one the user asked
about; it affects every reply.

**Independent Test**: In a session, send a message and confirm the reminder is attached; feed the
end-of-reply check a sample English reply, a Chinese reply, and a reply that is only a command or a
code block, and confirm only the English prose reply is sent back.

**Acceptance Scenarios**:

1. **Given** any message from the owner, **When** it is submitted, **Then** a one-line reminder to reply in Traditional Chinese is added to the assistant's context for that turn.
2. **Given** a finished reply with English prose and no Chinese at all, **When** the assistant is about to end its turn, **Then** the turn is not ended and the assistant is told to rewrite the reply in Traditional Chinese.
3. **Given** a finished reply that contains Traditional Chinese prose (with English code, paths, commands or identifiers in it), **When** the turn ends, **Then** it passes.
4. **Given** a reply that consists only of code, commands, paths or a very short acknowledgement, **When** the turn ends, **Then** it passes (too little prose to judge).
5. **Given** a reply that was already sent back once in the same turn, **When** the rewritten reply is checked, **Then** the check does not send it back again, so the session can never loop.

---

### User Story 2 - Changed and removed test assertions are visible (Priority: P2)

The project owner runs the full project check (or commits, which runs it). Besides pass or fail, the
output lists every test assertion and every test case that the current branch removed or changed
compared with where it started, and every test case or group it marked as skipped, with file and line.
The owner can review whether a change made a check weaker instead of relying on the assistant's word
that it is equivalent.

**Why this priority**: it protects the rule "never weaken checks" with evidence; less urgent than the
reply language because it only matters when tests change.

**Independent Test**: On a branch, change one assertion, delete another, delete a whole test case, mark
a test case as skipped and add a new assertion; run the full check; the report lists exactly the
changed, deleted, removed and skipped items, not the added assertion, and the check result is unchanged.

**Acceptance Scenarios**:

1. **Given** a branch that changed an existing assertion in a test file, **When** the full check runs, **Then** the report shows the old line, the file and the line number.
2. **Given** a branch that deleted an assertion, a test case or a whole test file, **When** the full check runs, **Then** each is listed as removed.
3. **Given** a branch that only adds tests or assertions, **When** the full check runs, **Then** the report says no assertions were changed or removed.
4. **Given** uncommitted changes to test files, **When** the full check runs, **Then** they are included in the report.
5. **Given** any report content, **When** the full check finishes, **Then** the pass or fail result is decided only by the analyzer, the tests and the language check, exactly as before; the report never fails the check.
6. **Given** the branch is `develop` or `main` itself, **When** the full check runs, **Then** the report states that there is no feature branch to compare and lists nothing.
7. **Given** a branch that added a skip marker to an existing or new test case or group, **When** the full check runs, **Then** the report lists it as skipped, with the file, the new line number and the new line.

---

### User Story 3 - Working conventions are written down (Priority: P3)

The assistant follows written rules for the remaining lapses: every single edit leaves a Dart file in a
state the analyzer accepts, so an analyzer error after an edit always means a real problem that is
fixed before anything else; a task that says "run the full check" is satisfied only by its own run;
temporary files go to the session scratchpad or the ignored development folder, never to the system
temporary folder. The owner can point to the rule when it is broken.

**Why this priority**: these rules need no tooling and cost little; they complete the review but carry
less risk than stories 1 and 2.

**Independent Test**: Read the project guidance and find each of the three rules, each with its reason;
the language check and the full check pass.

**Acceptance Scenarios**:

1. **Given** the project guidance, **When** the owner looks up how Dart files are edited, **Then** it says that each edit must leave the file analyzable (an import and its first use in the same edit, definitions before uses, a whole-file rewrite for large changes) and that an analyzer error reported after an edit is fixed before the next edit.
2. **Given** the project guidance, **When** the owner looks up the check tasks, **Then** it says that a task to run the full check is never satisfied by an earlier run.
3. **Given** the project guidance, **When** the owner looks up temporary files, **Then** it names the session scratchpad and the ignored development folder as the only places for them.

---

### Edge Cases

- A reply mixes a Chinese sentence with long English quotes (an error message, a log excerpt): it contains Chinese prose, so it passes.
- A reply is mostly a Markdown table whose cells are file names and English identifiers, with Chinese headings or a Chinese sentence: it passes; only prose outside code is counted, and any Chinese prose is enough.
- A reply contains only blocks that a Spec Kit skill prescribes in English (for example an "Extension Hooks" block) and nothing else: it is English prose without Chinese, so it is sent back once; the assistant adds the Chinese explanation around the block.
- The reply text cannot be read (no transcript, unreadable file, unexpected format): the check lets the turn end and does not block the session.
- The owner writes in English: the reply is still Traditional Chinese (the project rule does not depend on the owner's language).
- Sub-agents spawned by the assistant: their internal reports are not replies to the owner and are not checked.
- An assertion spans several lines and only one line changes: the changed line is listed with its file and line number.
- A test file is renamed without content changes: it is not reported as removed.
- A changed line in a test file that is not an assertion (a comment, a variable): it is not listed.
- The word "skip" in a comment or a test description: it is not a skip marker and is not listed.
- A skip marker that already existed at the starting point and is unchanged: it is not listed (only
  what the branch added).
- The repository has no `develop` branch (for example a fresh clone with only `main`): the report states that it cannot find the starting point and lists nothing; the check is not affected.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every message the owner submits MUST add a one-line reminder to reply in Traditional Chinese to the assistant's context for that turn.
- **FR-002**: Before the assistant ends a turn, its final reply MUST be checked: when the prose outside code spans and code blocks contains no Chinese character and at least a minimum amount of Latin-letter text, the turn MUST be sent back once with an instruction to rewrite the reply in Traditional Chinese.
- **FR-003**: The end-of-reply check MUST pass replies with any Chinese prose, replies below the minimum amount of prose, and replies that cannot be read; it MUST NOT send back the same turn twice.
- **FR-004**: The reply-language decision MUST be a function that can be tested on its own with sample replies (Chinese, English, code only, mixed, empty, unreadable input).
- **FR-005**: The full project check MUST print a report of test assertions and test cases that the current branch changed or removed compared with its starting point on `develop`, including uncommitted changes, with file, line and old content, and of skip markers the branch added to test cases or groups, with file, line and new content.
- **FR-006**: The report MUST NOT change the pass or fail result of the full check; it is information for review, saved to the development logs with the other check output.
- **FR-007**: The report MUST state clearly when nothing was changed or removed, and when there is no starting point to compare against.
- **FR-008**: The assertion report MUST be testable without the project's own history (for example in a throwaway repository), like the existing language check tests.
- **FR-009**: The project guidance MUST state that each edit of a Dart file leaves it analyzable and that an analyzer error after an edit is fixed before continuing.
- **FR-010**: The project guidance MUST state that a task to run the full check is satisfied only by its own run.
- **FR-011**: The project guidance MUST name the session scratchpad and the ignored development folder as the only places for temporary files.
- **FR-012**: The new hooks MUST be part of the development settings kept in the repository and installed by the existing install script, like the current hooks; the project guidance MUST describe them.
- **FR-013**: Every new file MUST be English and pass the language check; samples with Chinese text used by tests MUST be generated at run time, as in the existing language check tests.

### Key Entities

- **Reply-language decision**: input is the final reply text; output is pass or send back, with a reason; parameters are the minimum amount of prose and the character ranges that count as Chinese.
- **Assertion change report**: the list of changed or removed assertions and test cases on the current branch, each with file, line and old content, and of added skip markers, each with file, line and new content, plus a summary line (count, or "none", or "no starting point").

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In the sample set of the reply check, 100% of English-prose replies are sent back and 0% of Chinese, mixed, code-only or very short replies are sent back.
- **SC-002**: No turn is sent back more than once (0 loops in the tests).
- **SC-003**: For a branch with a known set of changes, the assertion report lists 100% of the changed and removed assertions and test cases and of the added skip markers, and 0 added assertions or test cases, non-assertion lines, or mentions of "skip" in comments and strings.
- **SC-004**: The full check result (pass or fail) is identical with and without assertion changes in every test case.
- **SC-005**: The full check takes no more than 2 seconds longer than before.
- **SC-006**: Each of the three conventions (valid intermediate edits, own check run, temporary file locations) can be found in the project guidance, with its reason.

## Assumptions

- The assistant's tooling supports a hook when a message is submitted (adding context) and a hook when a turn is about to end (able to send the turn back once and report whether it was already sent back); the plan confirms the exact mechanism.
- The end-of-reply check judges only the final reply of a turn; short messages between tool calls are covered by the reminder only.
- The minimum amount of prose is a small fixed number of Latin letters outside code (the plan chooses the value with the sample set); it exists so that one-line commands and acknowledgements are not judged.
- The starting point of a feature branch is where it forked from `develop`; feature branches are always created from `develop` (project workflow).
- "Assertion" means a call of the test framework's `expect` family; "test case" means a `test` or `testWidgets` declaration; "skip marker" means the `skip` argument of a `test`, `testWidgets` or `group` call; the plan confirms the exact patterns. Added skip markers were added to the scope after planning, at the owner's request, because skipping a test weakens it without removing a line.
- The report does not judge whether a change made a check weaker; it shows the evidence, and the owner judges.
- This is transition feature 3 of 3 (Constitution "Transition Period"): `legacy-design.md` and `format-comparison.md` are written alongside the plan; after this feature, the comparisons decide whether the legacy format is dropped.
- Item "re-run the full check for every check task" needs no tooling; it is a written rule (FR-010), followed from now on.
- Out of scope: checking messages between tool calls, translating replies automatically, failing the check because of assertion changes, any change to the app.
