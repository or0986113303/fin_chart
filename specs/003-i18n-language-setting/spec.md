# Feature Specification: Localized UI Text and Language Setting

**Feature Branch**: `003-i18n-language-setting`

**Created**: 2026-11-20

**Status**: Implemented

**Input**: User description: "Move user-visible UI text into localization resources with Traditional Chinese (default) and English, add an in-app language selector in the watchlist app bar menu, and remove the language check allow list" (the roadmap entry in `CLAUDE.md`, agreed during feature 001: Traditional Chinese by default, the choice applies inside the app only, the selector sits in the watchlist app bar menu)

## User Scenarios & Testing *(mandatory)*

Two groups use this feature: app users, who read the interface, and maintainers (the project owner and
Claude Code), who keep the repository English-only and guarded by the language check.

### User Story 1 - The app looks the same in Traditional Chinese (Priority: P1)

An app user starts the app and sees every screen exactly as today, in Traditional Chinese: the watchlist,
symbol search, chart page, chart legends, indicator sheet, empty states, hints, tooltips and error
messages. Behind the scenes every one of these texts now comes from a translation resource instead of
being written into the screens.

**Why this priority**: It is the foundation for the other stories; it removes Chinese text from the code
without changing what users see, so it is a safe, shippable step on its own.

**Independent Test**: Run the app and the user-flow tests with the default language; every text that was
visible before appears with the same wording, and no Chinese text remains in the application code
outside the Traditional Chinese translation resource.

**Acceptance Scenarios**:

1. **Given** a fresh install with no saved language, **When** the user opens any screen, **Then** all interface text is Traditional Chinese with the same wording as before the feature.
2. **Given** a text that includes values (a symbol, a period range, a price, an error detail), **When** it is shown, **Then** the values appear in the same place and format as before.
3. **Given** a label that a setting provides for display (for example a chart pane name or the CVD reset mode), **When** it is shown in the legend, the indicator sheet or the pane order list, **Then** it is the translated label of the current language.

---

### User Story 2 - Switch the interface to English (Priority: P2)

An app user opens the menu in the watchlist app bar, picks the language entry and chooses English or
Traditional Chinese. The whole interface switches at once, including the screen behind the menu and any
page opened afterwards. The choice is remembered: after closing and reopening the app (or reloading the
web page) the interface uses the chosen language.

**Why this priority**: It is the visible user value of the feature, but it needs story 1 first.

**Independent Test**: In the watchlist, choose English from the app bar menu; the watchlist, chart page,
indicator sheet and search page show English text; restart the app and English is still active; switch
back to Traditional Chinese and the original wording returns.

**Acceptance Scenarios**:

1. **Given** the watchlist in Traditional Chinese, **When** the user chooses English in the app bar menu, **Then** the watchlist text changes to English without restarting the app.
2. **Given** English is chosen, **When** the user opens a chart, the indicator sheet or the symbol search, **Then** all their text is English.
3. **Given** English is chosen, **When** the app is restarted or the web page reloaded (also on a chart page), **Then** English is still active.
4. **Given** the language menu is open, **When** the user looks at the choices, **Then** each language is named in its own language and the current one is marked.
5. **Given** the device or browser language is English, **When** the app starts for the first time, **Then** the interface is Traditional Chinese, because the setting applies inside the app only.

---

### User Story 3 - No Chinese text in code, no allow list (Priority: P3)

A maintainer runs the full project check. The language check no longer needs a list of tolerated
Chinese lines: Chinese text is allowed only in the Traditional Chinese translation resource, and tests
check interface text without containing Chinese themselves. Adding a Chinese string anywhere else in
the application code or tests fails the check, as it does in the rest of the repository.

**Why this priority**: It finishes the English-only repository rule that features 001 and 002 started;
it can only pass once stories 1 and 2 have moved every text.

**Independent Test**: Delete the allow list and run the full check; it passes. Add a Chinese string to a
screen file; the check fails and names the line. Add a Chinese word to the Traditional Chinese
translation resource; the check still passes.

**Acceptance Scenarios**:

1. **Given** the completed feature, **When** the full check runs, **Then** it passes and the allow list file no longer exists.
2. **Given** a new Chinese string in a screen, widget, model or test file, **When** the full check runs, **Then** it fails and reports the line.
3. **Given** a new or edited Traditional Chinese translation, **When** the full check runs, **Then** the language check accepts it.
4. **Given** a translation key exists in one language but not the other, **When** the full check runs, **Then** it fails.
5. **Given** a Chinese comment, or Chinese inside an expression embedded in a text, in the Traditional Chinese translation resource, **When** the full check runs, **Then** it fails and names the line and the kind (comment or code).

---

### Edge Cases

- A saved language value is missing, unknown or corrupt: the app uses Traditional Chinese and keeps working.
- Texts with values or plurals (for example "symbol already in the watchlist", period range errors, "N tolerated"): every language places the values correctly; English uses natural word order rather than the Chinese order.
- Error messages from the market data source: the app's own wording is translated, while details that come from the server or the network library (status codes, server text) are shown as received.
- Longer English text in narrow places (legend lines, segmented buttons for the CVD reset mode, tooltips): text stays readable at phone width without overlapping the chart or breaking the layout.
- The language is switched from the watchlist (the only place with the selector) while it shows a price error or after symbols were added or removed: the error text switches language, and the watchlist content and the navigation stack are kept. Errors on the chart page and validation errors in the indicator sheet are stored as values, not texts, so they appear in the current language whenever they are built.
- Symbols, numbers, prices, intervals (`15m`, `1h`, ...) and indicator names (MA, EMA, BB, RSI, MACD, Delta, CVD) are not translated.
- Number and date formats stay as they are today in both languages (this feature does not localize number or time formatting).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every user-visible text of the app MUST come from translation resources, one per supported language: widget texts, tooltips, hints, labels, empty-state texts, legend texts, validation messages, snack bar texts, the app's own error wording, and the display labels that settings provide (pane names, CVD reset modes and similar).
- **FR-002**: The supported languages MUST be Traditional Chinese and English; Traditional Chinese MUST be the default when no language has been chosen.
- **FR-003**: The Traditional Chinese wording MUST be identical to the wording before this feature, except where a text must change to carry a value in a translatable way, which MUST be listed in the plan.
- **FR-004**: The watchlist app bar MUST have a menu with a language entry that offers both languages, each named in its own language, with the current one marked.
- **FR-005**: Choosing a language MUST update all visible text immediately, without restarting the app or losing state.
- **FR-006**: The chosen language MUST be stored with the other settings and restored on the next start, including a web reload on any page; a missing or invalid stored value MUST fall back to the default.
- **FR-007**: The language MUST follow only the in-app setting, never the device or browser language.
- **FR-008**: Values inside texts (symbols, numbers, ranges, server error details) MUST be inserted by the translation, so each language can order them naturally.
- **FR-009**: Symbols, numbers, intervals and indicator abbreviations MUST NOT be translated; number and time formatting MUST stay unchanged.
- **FR-010**: Both languages MUST define the same set of texts; a text missing in either language MUST fail the full project check.
- **FR-011**: Application code and tests MUST contain no CJK text; the text content of the Traditional Chinese translation resource MUST be the only place in the application source where Chinese is allowed.
- **FR-012**: The language check allow list and the rules that serve only it MUST be removed; the language check MUST keep failing on any CJK text outside its exclusions.
- **FR-013**: Tests MUST verify interface text in both languages without writing Chinese in test files (for example by reading the expected text from the translation resources), and MUST cover the language switch, its persistence and the fallback for invalid stored values.
- **FR-014**: Existing behavior other than the interface language MUST be unchanged: the analyzer reports zero issues and every existing test passes (renamed or rewritten only where it matched Chinese text).
- **FR-015**: Project guidance (`CLAUDE.md`, `specs/architecture.md`) MUST describe how to add a new user-visible text in both languages and the new language check scope.
- **FR-016**: The language check MUST distinguish, inside Dart source files, comments, text content (string values) and other code. In the Traditional Chinese translation resource only text content may contain CJK; CJK in its comments or code (including expressions embedded in a text) MUST fail. A failure in a Dart file MUST name the file, the line and the kind (comment, text, code); a failure in any other file names the file and the line. (Added during planning, hence after FR-015.)

### Key Entities

- **Language setting**: the user's chosen interface language (Traditional Chinese or English); stored with the other settings; default Traditional Chinese.
- **Translation resource**: the complete set of interface texts for one language, each identified by a stable key, optionally with named values; the two resources have the same keys. The plan calls the Traditional Chinese resource the *text resource* (the one file where the language check accepts CJK text) and the code around the resources the *strings layer*; all three names refer to this entity.
- **Display label**: a text that a setting or model offers for display (for example a pane name); it becomes a key resolved in the current language instead of a fixed Chinese string.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 0 CJK lines in application code and tests outside the Traditional Chinese translation resource (down from 81 tolerated lines in 10 files), and the allow list file no longer exists.
- **SC-002**: 100% of the texts that were visible before the feature appear with the same wording in Traditional Chinese, checked against the inventory of the 81 tolerated lines.
- **SC-003**: Switching the language takes one menu choice from the watchlist and updates 100% of the visible text with no restart.
- **SC-004**: After a restart or web reload, the chosen language is active in 100% of trials, including on a chart page.
- **SC-005**: With English chosen, a walk through the watchlist, search, chart page and indicator sheet shows 0 Chinese texts and no layout overflow at phone width.
- **SC-006**: The full project check passes, with every existing test still present (or rewritten only to avoid Chinese) and new tests for both languages, the switch and persistence.

## Assumptions

- "Inside the app only" means the interface language does not follow the device or browser language and does not change anything outside the app; the first start is always Traditional Chinese.
- English wording is new; it uses the terms of `specs/architecture.md` (price pane, sub-pane, taker buy volume, interval) and short, standard trading terms (Open/High/Low/Close, Upper/Middle/Lower).
- Allowing CJK in the text content of the Traditional Chinese translation resource (and nowhere else in it) is part of this feature's agreed scope; it replaces the allow list that feature 002 introduced for this purpose and was approved by the user on 2026-11-20; any further exclusion needs the user's approval.
- The localization support of Flutter and its Material library is the expected mechanism, without new packages if possible; the plan confirms the choice against Constitution III and IV (it chose hand-written strings classes, see `research.md` Decision 1).
- Live updates, new indicators, number/date localization and more languages are out of scope.
- This is transition feature 2 of 3 (constitution "Transition Period"): `legacy-design.md` and `format-comparison.md` are written alongside the plan.
