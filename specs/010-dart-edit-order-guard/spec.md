# Feature Specification: Dart Edit Order Guard and Port Forwarding Cleanup

**Feature Branch**: `010-dart-edit-order-guard`

**Created**: 2026-11-25

**Status**: Draft

**Input**: User description: "010-dart-edit-order-guard: development guardrails for editing Dart files and for VS Code
port forwarding. (1) A PreToolUse hook on Edit/Write that refuses a second Edit of the same .dart file within one
assistant message (parallel tool calls), so an import or definition is always applied and analyzed before the edit that
uses it; the refusal explains the rule. (2) The post-edit analyzer hook reports unused_import / unused_element /
unused_field / unused_local_variable / unused_element_parameter warnings as information without blocking, while errors
and other warnings still block. (3) CLAUDE.md "Development Workflow" item 6 rewritten to the achievable rule: one Edit
per Dart file per message, import or definition first, Write for small files with distant changes. (4)
dev_config/vscode/settings.json gets "remote.restoreForwardedPorts": false, because Dart-Code forwards the random VM
service / DDS / DTD / DevTools ports of every debug session through vscode.env.asExternalUri() ("User Forwarded"), VS
Code never removes them and restores them all on every window reload; a window reload then clears the list.
Background: in 008 and 009 about a dozen edits used an import, type or member before adding it, including after the
owner approved the rule on 2026-11-25."

## User Scenarios & Testing *(mandatory)*

The user is the project owner working with the AI assistant in VS Code under WSL. The assistant changes Dart files
in steps; after every step a check analyzes the changed file and reports problems back at once (004). In 008 and 009
the assistant often sent several changes to one Dart file at the same time, with the change that uses a new import,
type or helper ahead of the change that adds it. The check then saw a half-written file and reported errors that were
only an artefact of the order; this happened about a dozen times, also after the owner approved a rule against it on
2026-11-25. Separately, every debug session leaves a growing list of unused forwarded ports in VS Code.

### User Story 1 - Changes to one Dart file arrive one at a time (Priority: P1)

When the assistant sends more than one change to the same Dart file at the same time, only the first is carried out;
each further one is refused before it touches the file, with an explanation: send one change per Dart file at a time,
the import or definition first, the use after its result. The assistant then sends the refused change again on its
own, after the first change was analyzed.

**Why this priority**: it removes the cause of the false analyzer errors seen in 008 and 009, mechanically instead of
by the assistant remembering a rule.

**Independent Test**: feed the check a step that changes a Dart file while an earlier change of the same file was sent
in the same batch: it is refused with the explanation; the same change sent alone afterwards passes; a change of a
different file in the same batch passes.

**Acceptance Scenarios**:

1. **Given** the assistant sends two changes to `lib/a.dart` at the same time, **When** the second one is about to run,
   **Then** it is refused, the file keeps the first change only, and the assistant is told the rule.
2. **Given** the assistant sends changes to `lib/a.dart` and `lib/b.dart` at the same time, **When** they run, **Then**
   both are carried out.
3. **Given** a change of `lib/a.dart` was refused, **When** the assistant sends it again in a later message, **Then** it
   is carried out.
4. **Given** the assistant sends two changes to a non-Dart file (for example a Markdown document) at the same time,
   **Then** both are carried out.
5. **Given** the information the check needs cannot be read, **Then** the change is carried out (the check never blocks
   the session).

---

### User Story 2 - Expected "not used yet" warnings do not stop the assistant (Priority: P2)

When a change adds an import, a helper or a field that the next change will use, the check after the change reports
the "not used yet" warning as information: the assistant sees it, but it is not treated as a problem to fix before
continuing. Errors and every other warning still stop the assistant until fixed. The full project check is unchanged:
it still requires zero analyzer issues, so a definition that never gets used still fails it.

**Why this priority**: with story 1 the assistant must add definitions before their use, which always produces such
warnings for one step; treating them as failures trains the assistant to ignore the check's output, which is how real
errors got lost in 003.

**Independent Test**: run the check on a file whose only issue is an unused import: it passes with the warning shown
as information; on a file with an unused import and an undefined name: it fails and lists both.

**Acceptance Scenarios**:

1. **Given** a Dart file whose only analyzer issues are "not used yet" warnings, **When** the check runs after a change,
   **Then** the assistant is shown the warnings as information and is not stopped.
2. **Given** a Dart file with an error, or with a warning of another kind, **When** the check runs, **Then** the
   assistant is stopped and shown every issue, as today.
3. **Given** a "not used yet" warning remains when the full project check runs, **Then** the full check fails as today.

---

### User Story 3 - The written rule matches what is enforced (Priority: P3)

The project instructions state the rule that is actually enforced and achievable: one change per Dart file at a time,
an import or definition before its use, rewriting a small file as a whole when one change spans distant places, and
that "not used yet" warnings in between are expected while errors are not. The old wording ("an import together with
its first use", impossible when they are far apart) is replaced.

**Why this priority**: the instructions are what a new session reads first; they must not ask for something the
assistant cannot do and the checks do not enforce.

**Independent Test**: read the Development Workflow section: the rule, its reason (008 / 009) and the two checks are
described, and nothing contradicts stories 1 and 2.

**Acceptance Scenarios**:

1. **Given** the instructions, **When** read, **Then** they describe one change per Dart file at a time, definitions
   before use, the information-only warnings and the refusal of a second change in one batch.

---

### User Story 4 - Debug sessions do not pile up forwarded ports (Priority: P3)

Each debug session forwards a few randomly numbered ports from WSL to Windows; when the session ends they stay listed
as forwarded although nothing listens on them, and reopening or reloading the window brings all of them back. With
this feature, reloading or reopening the window starts with an empty list of forwarded ports, so the list only holds
the ports of the current window's sessions.

**Why this priority**: the stale entries are harmless but clutter the Ports view (the owner counted 14); there is no
way to remove them automatically before each debug session, so clearing them on a window reload is the achievable
improvement.

**Independent Test**: start and stop a debug session, reload the window: the Ports view no longer lists that
session's ports; start a new web debug session: the app still opens in the Windows browser.

**Acceptance Scenarios**:

1. **Given** ports forwarded by earlier debug sessions, **When** the owner reloads the VS Code window, **Then** none of
   them is listed afterwards.
2. **Given** the setting is in place, **When** the owner starts web or Android debugging, **Then** debugging, hot
   reload and the browser connection work as before.

---

### Edge Cases

- Two changes to the same Dart file where the first fails (for example its text to replace is not found): the second
  is still refused; the assistant resends it alone after fixing the first.
- A rewrite of the whole Dart file together with a change of the same file at the same time: the second one is refused
  like two changes.
- The same Dart file named in two forms (relative and absolute path): treated as the same file.
- Three or more changes to one Dart file at the same time: only the first is carried out.
- Changes of the same file in consecutive messages: never refused.
- A Dart file outside `lib/`, `test/` and `tool/` (for example a generated file): the same rule applies to every `.dart`
  file of the project.
- Work by sub-agents: their changes are not checked (as for the language hooks in 006).
- A "not used yet" warning together with a "not used yet" warning of another file: only the changed file is analyzed,
  as today.
- The VS Code setting while working outside WSL: it only affects remote windows and is harmless elsewhere.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Before a change of a `.dart` file runs, the project MUST refuse it when an earlier change of the same file
  (same path after normalisation) was sent in the same assistant message; changes of other files and of non-Dart files
  are never refused by this rule.
- **FR-002**: A refusal MUST tell the assistant the rule (one change per Dart file per message; import or definition
  first; send the refused change again in a later message) and name the file.
- **FR-003**: The check MUST let the change run whenever its input or the conversation record cannot be read, and MUST
  NOT keep any state that could refuse a change in a later message.
- **FR-004**: The check after a change of a `.dart` file MUST treat the warnings `unused_import`, `unused_element`,
  `unused_field`, `unused_local_variable` and `unused_element_parameter` as information (shown to the assistant, not
  stopping it) when no other issue is reported; any error or any other warning MUST stop the assistant with the full
  list, as today.
- **FR-005**: The full project check (`scripts/check.sh`) MUST keep requiring zero analyzer issues (Constitution III).
- **FR-006**: The project instructions MUST state the enforced rule of FR-001 / FR-004 in place of the current wording of
  Development Workflow item 6, with the reason (008 / 009).
- **FR-007**: The VS Code workspace settings MUST stop restoring forwarded ports when a window is reloaded or reopened;
  debugging on the web and on Android MUST keep working.
- **FR-008**: The checks MUST be testable without Claude Code (inputs fed by tests), like the hooks of 004 and 006, and
  MUST take well under a second per change.

### Key Entities

- **Change of a file**: one step of the assistant that edits or rewrites a file; has the file path and belongs to one
  assistant message.
- **Assistant message**: the unit in which the assistant sends one or more steps at the same time.
- **Analyzer issue**: severity (error, warning, info), code (for example `unused_import`), file and line.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In the first feature implemented after this one, no analyzer error reported right after a change is caused
  by the order of changes within one message (checked in its handoff note).
- **SC-002**: 100 % of the tested cases of stories 1 and 2 behave as specified (refused, passed, information, stopped).
- **SC-003**: The check before a change adds at most 0.5 s per change; the check after a change takes no longer than
  today when the file has no issues, and at most 0.5 s longer when it has issues.
- **SC-004**: After a window reload, the Ports view lists no port forwarded by an earlier debug session.

## Assumptions

- The conversation record available to the checks tells which steps belong to the same assistant message (to be
  confirmed in planning; if it does not, the plan finds another reliable signal or the owner decides).
- Sub-agent work is out of scope, as in 006.
- Removing forwarded ports before each debug session is not possible from inside WSL (no command or interface reaches
  the list held by VS Code on Windows); clearing them on a window reload is the accepted alternative (owner,
  2026-11-25).
- `scripts/install_dev_config.sh` installs the new hook and the setting as for earlier hooks; the new hook takes effect
  in a new session.
- The dual design documents are required as for every feature; a short legacy document suffices.
