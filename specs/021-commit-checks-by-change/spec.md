# Feature Specification: Commit Checks Chosen by the Kind of Change

**Feature Branch**: `021-commit-checks-by-change`

**Created**: 2026-12-02

**Status**: Draft

**Input**: User description: "Commit checks chosen by the kind of change. Local commit checks (the pre-commit hook running
scripts/check.sh) run only the items that matter for what the commit changes. A document is every `.md` file anywhere in the
repository; every other file is code. A commit that changes only documents runs only the document checks (the language check
of documents) plus a new "consistency" item; a commit that changes only code runs every code item and the consistency item,
skipping the document language check; a commit that changes both runs everything. The consistency item is split out of the
tests (readme_test, check_items_test, integration_manifest_test) and runs for every kind of commit. Classification happens only
in hook runs, by comparing HEAD^{tree} with the tree being committed; no switch to skip checks; a manual scripts/check.sh run
still runs everything. Skipped items carry the parent tree's recorded success lines; an item whose parent result is missing or
not a success runs normally. The language item is split by --documents / --code modes. GitHub ci/<item> jobs keep running
every item for every push; scripts/report_checks.sh and scripts/verify_pr_checks.sh stay unchanged. The consistency item
becomes a required check (protection reapplied after owner approval). Needs a constitution amendment (owner approval).
Owner decisions of 2026-12-02 (abandoned attempt 022) are reused."

## Context

Since 020 every commit runs every local check item in the pre-commit hook, the integration tests on the Android emulator and
in headless Chrome included. A full run takes several minutes and can exceed ten. Most commits on a feature branch change only
Markdown documents (specifications, plans, tasks, handoff notes), and for them the analyzer, the tests and the integration
tests check exactly the same code as the parent commit did. The owner wants such commits to be fast without giving up any
check that can tell something new about them.

Owner decisions already made on 2026-12-02 (attempt 022, abandoned before implementation, reused here):

- A document is every file whose name ends in `.md`, anywhere in the repository; every other file is code.
- The tests that compare documents with code become their own "consistency" check item, run for every kind of commit.
- GitHub keeps running every `ci/<item>` job for every push; only the local items follow the new rule.

## Clarifications

### Session 2026-12-02

- Q: Should the language check be split into a document part and a code part (two items, `language` removed)? → A: No.
  The whole language check takes under a second, so `language` stays one item that runs for every kind of commit, like
  the consistency item; the required contexts only gain `consistency`, and the former User Story 4 (a code-only commit
  skipping the document language check) is dropped.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A documents-only commit runs only what documents can break (Priority: P1)

The owner (or the assistant) commits a change to Markdown files only, for example a new `spec.md` or a handoff note. The
pre-commit hook runs the language check and the consistency check, and records every other item as passed on the
parent tree, so the commit finishes in a fraction of the time of a full run and still gets one result per item for GitHub.

**Why this priority**: this is the reason for the feature; documents-only commits are the most frequent and the slowest
relative to what they change.

**Independent Test**: in a throwaway repository with the check flow and fake item commands, record full results for a commit,
then commit a change to one `.md` file; only the items that check documents run, every other item gets a result
line that names the parent tree, and the commit succeeds.

**Acceptance Scenarios**:

1. **Given** the parent commit's tree has a recorded success for every item, **When** a commit changes only `.md` files,
   **Then** the hook runs only the language check and the consistency check, and records every other item as a
   success marked "skipped: documents only; passed on parent tree <tree>".
2. **Given** a documents-only commit whose language check fails (for example CJK text in a `.md` file), **When**
   the hook runs, **Then** the commit is cancelled, as today.
3. **Given** a documents-only commit that makes README disagree with the check item list, **When** the hook runs, **Then**
   the consistency check fails and the commit is cancelled.
4. **Given** a documents-only commit was made, **When** it is pushed, **Then** GitHub receives one `local/<item>` status per
   item exactly as for a full run, and the pull request's required checks are complete.

---

### User Story 2 - Nothing is skipped that has not passed on the same content (Priority: P1)

Whenever the hook cannot prove that an item passed on content the commit leaves unchanged, it runs the item. A mixed commit,
a commit whose parent results are missing or failed, a first commit, a manual `scripts/check.sh` run and every GitHub run
check everything.

**Why this priority**: the feature must not weaken any check (Constitution III); a skip is acceptable only as a carried
result of the same content.

**Independent Test**: in throwaway repositories, commit mixed changes, changes on a parent without results, on a parent
with a failed item, and run `scripts/check.sh` by hand; every item runs in each case.

**Acceptance Scenarios**:

1. **Given** a commit that changes `.md` files and code, **When** the hook runs, **Then** every item runs.
2. **Given** a documents-only commit whose parent tree has no recorded result for an item, or a result that is not a
   success, **When** the hook runs, **Then** that item runs normally; only items with a recorded success are carried.
3. **Given** any working tree, **When** the owner runs `scripts/check.sh` (with or without `--only`) outside the hook,
   **Then** every selected item runs, as today.
4. **Given** a push of a documents-only commit, **When** the GitHub workflow runs, **Then** every `ci/<item>` job runs in
   full.
5. **Given** no switch, variable or option, **When** anyone looks for a way to skip items, **Then** there is none: the
   choice depends only on the files the commit changes and on the recorded results.

---

### User Story 3 - The consistency check is its own item (Priority: P2)

The tests that compare documents with code (README against the scripts and launch configurations, the check item list against
README and the workflows, the integration manifest against its data model and the quickstarts) leave the general test item
and become the "consistency" item, run locally for every kind of commit and on GitHub, and required for merges like the
other required items.

**Why this priority**: it is what keeps a documents-only commit from making the documents wrong about the code; without it
User Story 1 would skip those tests.

**Independent Test**: `scripts/check_items.sh --list` names the consistency item; `scripts/check.sh --only consistency` runs
exactly those test files; the general test item no longer runs them; the planned protection requires `local/consistency` and
`ci/consistency`.

**Acceptance Scenarios**:

1. **Given** the item list, **When** it is printed, **Then** it contains a consistency item that runs locally and on GitHub
   and is required on `develop` and `main`.
2. **Given** a full run, **When** the test item and the consistency item finish, **Then** each of the three test files ran
   exactly once.
3. **Given** the planned protection, **When** it is compared with GitHub (`github-settings`), **Then** it differs until the
   owner approves and the protection is applied again; afterwards it matches.

---

### Edge Cases

- A code-only commit runs every current item, because no current item checks documents only; the rule still carries an
  item that checks only documents, should one be added later.
- A commit that changes nothing (for example a message-only amend): no file of either kind changed, so every item with a
  recorded success on the parent tree is carried and the rest run.
- A first commit, or a commit on a parent that cannot be read: every item runs.
- A merge commit (for example `git merge develop` on a branch): compared with the first parent's tree like any commit, so a
  merge that brings code runs everything.
- Renaming, adding or deleting a `.md` file is a document change; renaming a `.md` file to another extension, or the
  reverse, changes a code path and counts as code.
- Only the lower-case extension `.md` counts as a document; `.MD`, `.markdown` and files without an extension are code (the
  safe direction).
- A carried result whose parent result was itself carried still names the tree on which the item really ran.
- Items that ask outside services (`github-settings`, the integration tests) are carried like the others on a
  documents-only commit; GitHub still runs its own jobs in full for every push.
- A file with mode or symlink changes only: counted by its path like any change.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every file whose path ends in `.md` (lower case) is a document; every other path is code. A commit's kind is
  derived from the paths that differ between the parent commit's tree and the tree being committed: documents only, code
  only, both, or none.
- **FR-002**: The kind is determined only when the pre-commit hook runs the checks. A run of `scripts/check.sh` outside the
  hook runs every selected item, as today. The hook hands the committed tree and the parent tree to the check; this
  hand-over is not a switch: it can only carry results of content identical to what is being checked (the working tree
  must match the handed tree), so setting it by hand cannot skip a check of changed content.
- **FR-003**: Each check item states which kinds of change it checks: documents, code, or both. The language check and the
  consistency item check both; every other current item checks code.
- **FR-004**: In a hook run, an item is skipped only when the commit changes nothing of the kind it checks and the parent
  tree has a recorded success for that item. Every other item runs.
- **FR-005**: A skipped item gets a recorded success under the committed tree whose summary reads "skipped: documents only;
  passed on parent tree <tree>" (or "code only", or "no changes"), naming the tree on which the item last ran; recorded
  results otherwise keep their current form, so the reports to GitHub and the verification are unchanged.
- **FR-006**: The language check stays one item, unchanged, and runs for every kind of commit (it takes under a second);
  its name, rules, exclusions and log stay as they are.
- **FR-007**: A new consistency item runs the tests that compare documents with code (`readme_test.dart`,
  `check_items_test.dart`, `integration_manifest_test.dart`, moved from `test/tool/` to `test/consistency/`); the general
  test item no longer runs them, so each runs exactly once in a full run.
- **FR-008**: The consistency item runs locally and on GitHub and is required on `develop` and `main`; the planned branch
  protection includes it, and the protection on GitHub is applied again only after the owner approves.
- **FR-009**: The GitHub workflow keeps running every `ci/<item>` job for every push; no GitHub job depends on the kind of
  change.
- **FR-010**: There is no switch, environment variable or option that skips items or forces a kind; the hook has no way to be
  told to skip. The tree hand-over of FR-002 is the only input besides the files and the recorded results, and a wrong
  hand-over makes every item run.
- **FR-011**: The constitution's Development Workflow is amended (with the owner's approval, through `/speckit-constitution`)
  to say that every commit runs every check item that applies to what it changes, carrying the parent's successes for the
  rest, and that GitHub runs every item.
- **FR-012**: The behaviour is covered by script tests in throwaway repositories with fake item commands: each kind of
  change, missing and failed parent results, the carried summary, a first commit, a merge, a manual run, and the absence of
  a skip switch.
- **FR-013**: README, `CLAUDE.md` and `specs/architecture.md` describe which items run for which kind of change.

### Key Entities

- **Change kind**: documents only, code only, both, or none; derived from the changed paths between the parent tree and the
  committed tree.
- **Check item**: an existing entry of the item list, extended with the kinds of change it checks.
- **Recorded result**: an existing line of the result record of a tree (item, state, summary, time); a carried result is a
  success whose summary names the tree where the item ran.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A documents-only commit on a parent with full recorded results runs only the 2 items that check documents
  (`language` and `consistency`) of the 16 local items and carries the other 14. Expected effect, measured and recorded
  but not a pass condition: under 2 minutes on the owner's machine, against several minutes (often over 10) for a full run.
- **SC-002**: A code-only or mixed commit runs every local item; compared with a full run before this feature it adds
  only the consistency item, and each of the three moved test files runs exactly once. Expected cost, measured and
  recorded but not a pass condition: one more test start, at most about 60 seconds.
- **SC-003**: In 100 % of the script test cases, an item that is not carried runs, and no item is carried without a recorded
  success on the parent tree.
- **SC-004**: After pushing a documents-only commit, the pull request shows every required check, with the same set of
  `local/<item>` statuses as a full run, and can be merged once they are green.
- **SC-005**: For the head of this branch's pull request, every required `ci/<item>` result agrees with the
  `local/<item>` result of the same item (no failure that GitHub finds and the local hook missed; the informational
  `ci/test-timing` is not compared); checked from the verifier's verdict for that head (`pass` means every required
  context is green on both sides).

## Assumptions

- The owner's machine is the reference for timings; the integration tests dominate the full run time.
- Results recorded on another machine are not available; a fresh clone runs everything on its first commit.
- Carrying the results of items that ask outside services is accepted: GitHub still runs its own jobs for every push, and the
  next code commit runs them locally again.
- The numbering restarts at 021: the abandoned attempts 021 (LTH / STH) and 022 left no directory, branch or commit.
- Applying the new branch protection is a GitHub settings change and is done only after the owner approves it.
