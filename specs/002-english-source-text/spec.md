# Feature Specification: English Source Text

**Feature Branch**: `002-english-source-text`

**Created**: 2026-11-20

**Status**: Draft

**Input**: User description: "Translate the remaining Chinese comments and test names in lib/ and test/ to English and extend the language check to cover lib/ and test/, with UI strings allow-listed until feature 003"

## User Scenarios & Testing *(mandatory)*

The "users" of this feature are the people and agents who read, review and maintain the code:
the project owner, Claude Code, and anyone reading test reports. App users see no change.

### User Story 1 - Read every code comment in English (Priority: P1)

A maintainer opens any application source file or test file and reads all explanatory comments
(including documentation comments) in English, consistent with the rest of the repository, which
became English-only in feature 001.

**Why this priority**: Comments explain intent; they are what a reader relies on most, and today 18
files mix Chinese comments with English ones.

**Independent Test**: Search all application source and test files for CJK characters inside comments;
none are found, and each translated comment still describes the code next to it.

**Acceptance Scenarios**:

1. **Given** a source file with Chinese comments, **When** the feature is complete, **Then** every comment in that file is English and states the same meaning as before.
2. **Given** a line that holds both user-visible text and a trailing Chinese comment, **When** the feature is complete, **Then** the comment is English and the user-visible text is unchanged.

---

### User Story 2 - Read test names and developer messages in English (Priority: P2)

A maintainer runs the test suite and reads every test name and test group name in English in the
report. Error messages meant only for developers (for example, rejected arguments) are English too.

**Why this priority**: Test reports and developer messages are read on every check run; Chinese names
make failures harder to search and discuss in English documents.

**Independent Test**: Run the test suite and inspect the report: every test and group name is English,
and the number of tests and their results are unchanged.

**Acceptance Scenarios**:

1. **Given** the test suite with Chinese test names, **When** the feature is complete, **Then** the report lists the same number of tests, all passing, all named in English.
2. **Given** a developer-only error message in Chinese, **When** the code path raises it, **Then** the message is English.

---

### User Story 3 - The language check guards source and tests (Priority: P3)

When someone adds a Chinese comment, test name or developer message anywhere in the application source
or tests, the full project check fails and points to the line. The Chinese user-visible text that
remains until localization (feature 003) is tolerated, and the tolerated set is explicit and reviewable.

**Why this priority**: Without the guard, Chinese text returns with the next change; it depends on
stories 1 and 2 being complete first, otherwise the check cannot pass.

**Independent Test**: Add one Chinese comment to a file that also contains tolerated user-visible text,
and one to a file that has none; the full check fails for both, naming each line. Remove them and the
check passes.

**Acceptance Scenarios**:

1. **Given** the completed feature, **When** the full check runs, **Then** it passes with source and tests included in the language scan.
2. **Given** a new Chinese comment in a file that contains tolerated user-visible text, **When** the full check runs, **Then** it fails and reports that line.
3. **Given** a new Chinese user-visible string that is not in the tolerated set, **When** the full check runs, **Then** it fails.

---

### Edge Cases

- A comment quotes user-visible Chinese text (for example, describing which label is shown): the comment is written in English and refers to the text by its meaning or its identifier, not by the Chinese characters.
- Full-width punctuation (for example the full-width parenthesis U+FF08 or colon U+FF1A) inside comments counts as CJK and is replaced by ASCII punctuation.
- A test name describes a user-visible Chinese label: the name is English; the assertion that matches the Chinese text stays as it is, because the text it checks is unchanged.
- Test assertions that compare against Chinese user-visible text are part of the tolerated set until feature 003, because they must match the unchanged UI.
- A translation would change the length of a string the layout depends on: not applicable, because user-visible strings are not changed in this feature.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every comment and documentation comment in the application source and the tests MUST be English and MUST keep its original meaning.
- **FR-002**: Every test name and test group name MUST be English and MUST describe the same behavior as before.
- **FR-003**: Messages produced for developers only (argument validation errors and similar messages that the app never shows to users) MUST be English.
- **FR-004**: User-visible text MUST stay exactly as it is, including tooltips, labels, hints, empty-state texts, legend texts, error messages shown on screen, and the test assertions that match them.
- **FR-005**: The project language check MUST scan the application source and the tests.
- **FR-006**: The language check MUST tolerate only the user-visible text listed in an explicit, reviewable inventory; any other CJK text in source or tests MUST fail the check, including comments placed in files that also contain tolerated text.
- **FR-007**: The tolerated inventory MUST contain no more entries than the user-visible Chinese text present when this feature starts, and it MUST be removable entirely when feature 003 moves the text into localization files.
- **FR-008**: The app's behavior MUST be unchanged: the analyzer reports zero issues and every existing test passes, with the same number of tests as before the feature.
- **FR-009**: Translated terms MUST be consistent with the terminology of `specs/architecture.md` (for example price pane, sub-pane, taker buy volume, Delta, CVD, interval).
- **FR-010**: Project guidance that says source and tests are excluded from the language check MUST be updated to describe the new scope and the tolerated inventory.

### Key Entities

- **Tolerated UI text inventory**: the list of user-visible Chinese text that the language check accepts until feature 003; each entry identifies where the text appears; the list only shrinks.
- **Source text categories**: comments, test names, developer-only messages (translated now) and user-visible text (kept until localization).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 0 comments, test names or developer-only messages in the application source and tests contain CJK characters (down from about 75 such lines across 18 files today: about 44 comment lines, 29 test name lines, 2 developer messages).
- **SC-002**: The test report lists the same number of tests as before the feature (117), all passing, and 100% of their names are English.
- **SC-003**: 100% of the user-visible text is byte-for-byte identical before and after the feature.
- **SC-004**: In both verification cases of User Story 3 (a file with tolerated text and a file without), adding a single Chinese comment makes the full check fail, and removing it makes the check pass again.
- **SC-005**: A reviewer can read the complete tolerated inventory in one place and confirm in under 5 minutes that every entry is user-visible text.

## Assumptions

- "User-visible" means anything the app can render on screen: widget texts, tooltips, hints, labels that models provide for display (for example pane names and indicator labels), and error messages that screens show to the user (the market data error messages are displayed through the error view, so they count as user-visible).
- "Developer-only" means messages never rendered by the app, such as argument validation errors in the indicator functions.
- Localization infrastructure, language selection and translating user-visible text are out of scope; they belong to feature `003-i18n-language-setting`.
- No new packages are needed; the change touches comments, test names, developer messages, the language check and project guidance only.
- This is transition feature 1 of 3 (constitution "Transition Period"): `legacy-design.md` and `format-comparison.md` are written alongside the plan; the comparison may be brief (decision D12 of feature 001).
