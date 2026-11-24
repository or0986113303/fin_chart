# Feature Specification: Reply-Language Guardrails Beyond the Final Reply, and a Lock File Report

**Feature Branch**: `006-reply-language-guards`

**Created**: 2026-11-23

**Status**: Draft

**Input**: User description: "Reply-language guardrails beyond the final reply, plus a lock file change report (extends 004-dev-guardrails). Problem observed on 2026-11-23 in feature 005: the assistant wrote AskUserQuestion questions and options in English, wrote most short messages between tool calls in English, and wrote Bash command descriptions and visible thinking in English, although CLAUDE.md requires Traditional Chinese for everything shown to the user; the 004 Stop hook only checks the final reply, and the UserPromptSubmit reminder was ignored for the rest. Also in 005, a commit carried an unintended transitive pubspec.lock change (jni 1.1.2 to 1.2.1) without a matching pubspec.yaml change, which flutter pub get later reverted, so it reached develop and main unnoticed. Wanted: (1) a PreToolUse hook on AskUserQuestion that rejects questions, headers, option labels and descriptions whose prose is not Chinese (same judgment as tool/reply_language.dart) and tells the assistant to rewrite them in Traditional Chinese; (2) a PostToolUse check that reads the assistant text written since the last check from the transcript and, when it is English prose, feeds back that the next message must be in Traditional Chinese; (3) the Stop hook checks all assistant text of the turn, not only the final reply, sending the turn back once with the offending passages; (4) optionally the Bash tool description field is checked like AskUserQuestion; (5) a CLAUDE.md rule that visible thinking is written in Traditional Chinese, stated as best effort because it cannot be checked mechanically; (6) a pre-commit report (report only, never failing, like the assertion report) of pubspec.lock changes that have no matching pubspec.yaml change, listing the packages whose versions changed. The hooks must never block the session permanently (a send-back happens at most once per text, unreadable input passes), stay testable without Claude Code, and keep code, paths, identifiers and commands exempt as in 004."

## Clarifications

### Session 2026-11-23

- Q: Should command descriptions be checked at all, given each stop forces the command to be resubmitted? → A: Yes; an English description stops the command (story 4 as written), with a lower minimum length for one-line descriptions.
- Q: The plan's research found that the assistant's visible reasoning is often readable after a step (43 of 232 reasoning blocks in the 005 session had text, 8 of them English). Should English reasoning be reported? → A: Yes; it is reported to the assistant at the next step like a message, but never stops a step and never sends a turn back (reasoning cannot be rewritten).

## User Scenarios & Testing *(mandatory)*

The user is the project owner working with the AI assistant in VS Code. The owner reads everything the
assistant shows: its replies, the questions it asks with choices, the short messages it writes between
steps, the one-line descriptions of the commands it runs, and its visible reasoning. The project rule is
that all of this is in Traditional Chinese (code, commands, paths and identifiers excepted). Feature 004
checks only the final reply of a turn; in feature 005 the questions, the messages between steps and the
command descriptions were written in English for a long stretch without anything stopping it. The same
feature also committed an unintended dependency version change that nobody noticed until much later.

### User Story 1 - Questions to the owner are always in Chinese (Priority: P1)

When the assistant asks the owner a question with choices, the question, its short header and every
choice (label and description) reach the owner in Traditional Chinese. A question written in English is
stopped before the owner sees it, and the assistant is told to ask again in Traditional Chinese.

**Why this priority**: questions are where the owner makes decisions; an English question is the most
disruptive case, and it can be stopped before it is shown, so the owner never sees it.

**Independent Test**: feed the check a question whose texts are English and confirm it is rejected with
the rewrite instruction; feed it a Chinese question (with English identifiers inside) and confirm it
passes; feed it the same English question a second time and confirm it passes (no endless loop).

**Acceptance Scenarios**:

1. **Given** the assistant prepares a question whose question text, header and choices are English prose, **When** it is about to be shown, **Then** it is not shown and the assistant receives an instruction to ask it again in Traditional Chinese, keeping code, commands, paths and identifiers as they are.
2. **Given** a question written in Traditional Chinese that names files, commands or English identifiers, **When** it is about to be shown, **Then** it is shown unchanged.
3. **Given** a question that was already stopped once, **When** exactly the same question is prepared again, **Then** it is shown, so a session is never stuck.
4. **Given** malformed or unexpected input to the check, **When** the check runs, **Then** the question is shown (the check never blocks on its own errors).

---

### User Story 2 - Messages between steps are corrected right away (Priority: P2)

When the assistant writes an English message between steps of a longer task, it is told at its next step
that the message broke the rule and that the following messages must be in Traditional Chinese. At the end
of the turn, every message of the turn is checked, not only the last one; when English messages remain,
the turn is sent back once with those passages quoted, so the assistant restates them in Chinese.

**Why this priority**: these messages are the bulk of what the owner reads during long tasks; catching
them at the next step limits a lapse to one message instead of a whole session.

**Independent Test**: with recorded conversation transcripts, confirm that the per-step check reports an
English message written since the previous check and stays silent for Chinese messages and for messages
already reported; confirm that the end-of-turn check quotes the English passages of the whole turn and
sends back at most once.

**Acceptance Scenarios**:

1. **Given** the assistant wrote an English message before running a step, **When** that step finishes, **Then** the assistant is told that the message was not in Traditional Chinese and that its next messages must be.
2. **Given** the assistant wrote only Chinese messages (with code and paths inside), **When** a step finishes, **Then** nothing is reported.
3. **Given** an English message was already reported at an earlier step, **When** later steps finish, **Then** it is not reported again.
4. **Given** a turn whose final reply is Chinese but which contains English messages between steps, **When** the turn ends, **Then** it is sent back once with the English passages quoted (shortened), asking for a short Chinese restatement of them.
5. **Given** a turn that was already sent back once, **When** it ends again, **Then** it ends.
6. **Given** the assistant's visible reasoning before a step is English and readable, **When** that step finishes, **Then** the assistant is told that its reasoning should be in Traditional Chinese; the step and the end of the turn are not affected otherwise.

---

### User Story 3 - Unintended dependency lock changes are reported before committing (Priority: P3)

When a commit would change the resolved dependency versions (the lock file) while the declared
dependencies (the manifest) are unchanged, the owner and the assistant see a report listing the packages
whose versions changed, before the commit is made. The report informs; it never stops the commit.

**Why this priority**: an unexpected version change is rare but reaches the stable branch silently; a
report is cheap and needs no decision unless something appears in it.

**Independent Test**: in throwaway repositories, stage a lock file change without a manifest change and
confirm the report lists each changed package with old and new versions; stage both together and confirm
the report says the change matches a manifest change; stage neither and confirm it says nothing changed;
confirm the commit proceeds in every case.

**Acceptance Scenarios**:

1. **Given** a lock file that differs from the last commit while the manifest does not, **When** the full check runs (also before a commit), **Then** the report lists every package whose version changed, with old and new versions, and says the manifest did not change.
2. **Given** a lock file and a manifest that both differ from the last commit, **When** the check runs, **Then** the report lists the changed packages and says the manifest changed too (expected).
3. **Given** no lock file change, **When** the check runs, **Then** the report says there is no lock file change.
4. **Given** any of the above, **When** the check finishes, **Then** its result (pass / fail) is the same as without the report.

---

### User Story 4 - Command descriptions in Chinese (Priority: P4)

The one-line description the assistant attaches to each command it runs is shown to the owner; it is in
Traditional Chinese. An English description is stopped like an English question (story 1).

**Why this priority**: the descriptions are short and frequent; useful for consistency, but each stop costs
a retry of the command, so it comes last and can be dropped without affecting stories 1–3.

**Independent Test**: as story 1, with command descriptions instead of questions.

**Acceptance Scenarios**:

1. **Given** a command whose description is an English sentence, **When** it is about to run, **Then** it does not run and the assistant is told to give the description in Traditional Chinese.
2. **Given** a command whose description is Chinese, or which has no description, **When** it is about to run, **Then** it runs.
3. **Given** a command already stopped once for the same description, **When** it is submitted again unchanged, **Then** it runs.

---

### Edge Cases

- Texts that are mostly code, paths, commands or identifiers (e.g. a choice labelled `pubspec.lock`): only the remaining prose is judged, as in 004; when too little prose remains, the text passes.
- Very short texts (a header of one word, a description of three words): judged together with the rest of the same question; a command description is judged with a lower minimum length than a reply, so that short English sentences are still caught.
- Text written by sub-agents, tool output and file contents are not the assistant's messages to the owner and are never judged.
- Transcripts that cannot be read, are incomplete or have an unknown shape: nothing is reported.
- The assistant's visible reasoning: judged when its text is readable after a step and reported once; reasoning that is hidden or redacted is not judged, so the written rule stays best effort.
- A repeated identical English question after one stop: shown (no loop); a changed but still English question: stopped again, because it is a new text.
- Lock file changes that only reorder entries or change checksums of the same version: not listed as version changes.
- The report compares the working tree (staged and unstaged changes alike) with the last commit, like the rest of the check, which runs on the working tree.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: A question with choices that the assistant is about to show MUST be judged on all of its texts together (question, header, choice labels, choice descriptions) with the reply-language rule of 004 (prose after removing code, commands, paths and identifiers must contain Chinese when it has enough letters); when it fails, it MUST NOT be shown and the assistant MUST receive an instruction to ask it again in Traditional Chinese.
- **FR-002**: An identical question MUST be stopped at most once; the second identical submission MUST be shown.
- **FR-003**: After each step, the assistant's messages written since the previous check MUST be judged; when one fails, the assistant MUST be told at that step, and each message MUST be reported at most once.
- **FR-004**: At the end of a turn, all of the assistant's messages of the turn (not only the final reply) MUST be judged; when any fails, the turn MUST be sent back once, quoting the failing passages (shortened); a turn already sent back MUST end.
- **FR-005**: Command descriptions MUST be judged like questions (FR-001, FR-002), with a lower minimum length suited to one-line descriptions, and an English description MUST stop the command (owner decision 2026-11-23: stop, not report afterwards).
- **FR-006**: Every check MUST pass (show, run, stay silent) when its input cannot be read or has an unexpected shape, and MUST never stop the session permanently.
- **FR-007**: Sub-agent text, tool output and file contents MUST NOT be judged.
- **FR-008**: The project rules MUST state that the assistant's visible reasoning is written in Traditional Chinese (best effort, because hidden reasoning cannot be judged); readable reasoning written since the previous check MUST be judged after each step and a failing one reported to the assistant once, without stopping a step or sending a turn back (owner decision 2026-11-23).
- **FR-009**: The full check MUST end with a report of lock file version changes (package, old version, new version) and whether the manifest changed too; the report MUST NOT change the check's result.
- **FR-010**: All checks MUST be testable without the assistant running: from recorded inputs and throwaway repositories, as in 004.
- **FR-011**: The existing 004 behavior (reminder every turn, final-reply check, assertion report) MUST keep working; where this feature replaces part of it, the replacement MUST cover the same cases.

### Key Entities

- **Assistant text**: a piece of text the assistant shows the owner: a question with choices, a message between steps, the final reply, a command description. Judged by the 004 rule.
- **Check verdict**: pass, or send back / stop with a reason and, for end-of-turn checks, the quoted passages.
- **Already-handled marker**: what lets a check stop or report a given text only once (a stopped question, a reported message, a sent-back turn).
- **Lock file change**: a package whose resolved version differs between the last commit and the working tree, plus whether the manifest changed.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In a session after this feature, no English question with choices reaches the owner except a repeated one after one stop; verified by the automated cases of story 1 and by a manual attempt.
- **SC-002**: An English message between steps is reported to the assistant no later than the next step in 100% of the recorded test transcripts.
- **SC-003**: A turn with English messages between steps is sent back exactly once, and a turn without them is never sent back, in all recorded test transcripts.
- **SC-004**: A lock file version change without a manifest change is listed by package with old and new versions in 100% of the throwaway-repository cases, and the check result is unchanged in all of them.
- **SC-005**: No check ever keeps the session from continuing: every malformed-input case passes.
- **SC-006**: All existing automated checks still pass, and the new behavior is covered by automated tests that run without the assistant.

## Assumptions

- The judgment rule (Han ideograph present in the prose, or fewer than 30 Latin letters of prose) is reused from 004 unchanged for questions and messages; only command descriptions get a lower minimum (to be set in the plan).
- The assistant tool environment lets a check stop a question or command before it is shown or run, and lets a check after a step pass a message back to the assistant; the plan verifies the exact mechanism, including whether messages written before a step are already readable when the step finishes.
- The 004 reminder line stays; this feature adds checks, it does not remove the reminder.
- The lock file report covers the Flutter/Dart lock file and manifest of this project only.
- Visible reasoning is only partly readable by a check (often hidden or redacted), so the report covers the readable part and the written rule covers the rest.
- These checks are development tooling: they live with the other development hooks and are installed the same way; the app is unchanged.
