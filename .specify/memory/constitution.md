<!--
Sync Impact Report
- Version change: 2.2.0 -> 2.3.0 (MINOR: the per-commit check runs the items that apply to what a
  commit changes and carries the parent tree's recorded successes for the rest; materially expanded
  guidance, no principle removed or redefined)
- Modified principles: none
- Modified sections: Development Workflow (the bullet "Every commit runs the full check and the
  integration tests" now states which items a commit runs, when a result is carried, and that manual
  runs and GitHub run every item)
- Added sections: none
- Removed sections: none
- Templates: .specify/templates/overrides/tasks-template.md (Phase Rules: "the pre-commit hook runs
  it for every commit") and plan-template.md stay true: the hook still runs scripts/check.sh for
  every commit. CLAUDE.md, README.md and specs/architecture.md are updated by 021 T025-T027.
  Owner's approval on 2026-12-02 (021 FR-011, T001).
- Deferred items: none
- Previous amendment: 2.1.0 -> 2.2.0 on 2026-12-01 (020: integration tests on every commit, per-item
  reports, pull requests with green required checks, guidance for development tooling).
-->

# fin_chart Constitution

## Core Principles

### I. Design First

Every change, including bug fixes, starts with `/speckit-specify` on `develop`, which creates
the `NNN-slug` branch and `specs/NNN-slug/spec.md`. A bug-fix spec may be short but MUST
contain reproduction steps and acceptance criteria.

- `plan.md` MUST contain a **Design Delta** against `specs/architecture.md` and every related
  `specs/NNN-*/` or `specs/legacy/` document: what changes in components, flows, classes and
  stored data, which files and classes are added, changed or removed, and whether the plan
  conflicts with the current design.
- Implementation starts only after the design has been summarized to the user and confirmed.
- When the implementation has to diverge from the design, update the design documents first
  and record the reason in them.

Rationale: decisions are cheapest to change on paper, and the Design Delta keeps
`specs/architecture.md` the accurate picture of `develop`.

### II. Testability First

Code that can be tested takes priority over code that merely runs. This is how Design First
applies to the shape of the code, not a competing rule.

- Decide how each change is verified before writing it; write or update the tests first.
- Every functional requirement, acceptance scenario and success criterion MUST be verified by an
  automated test that runs without a person: unit and widget tests under `flutter test`
  (`scripts/check.sh`), or integration tests for what `flutter test` cannot reach.
- Logic (indicator calculations, parsing, state changes) lives where it can be tested without
  the UI or the network: pure functions, repository fakes, `ChangeNotifier` state.
- Code that `flutter test` cannot reach (platform plugins, real devices, the real network) MUST
  be kept in a thin wrapper behind an interface: everything around it is tested with a fake, and
  the wrapper itself is covered by automated integration tests (`integration_test` from the
  Flutter SDK, run on the Android emulator and in headless Chrome by
  `scripts/integration_test.sh`). `plan.md` lists every such wrapper and the integration test
  that covers it.
- Development tooling that calls external tools or services (GitHub, the Android SDK) is
  covered by script tests with fake tools, plus automated verification against the real service
  where one exists.
- Manual checks (for example a `quickstart.md` walk-through) MAY supplement the automated tests
  but MUST NOT be the only verification of anything.

Rationale: the analyzer and automated tests are the only reliable proof that a change works and
keeps working; a check that needs a person is skipped sooner or later and proves nothing about
later changes.

### III. Never Weaken Checks

Do not delete or skip failing tests, loosen assertions, add `// ignore:` comments, change
`analysis_options.yaml`, widen `scripts/check_language.sh` exclusions, or bypass git hooks
(`--no-verify`, `-n`) to make checks pass. Any exception requires the user's explicit approval
before it is made.

Rationale: a check that is weakened to pass no longer protects anything.

### IV. Minimal Dependencies

Add a package only with a stated reason: what it solves and why the Dart/Flutter SDK is not
enough. Prefer packages published by the Dart and Flutter teams. The reason is recorded in the
feature's `plan.md` or `research.md`.

Rationale: every dependency is code to audit, upgrade and keep working on Android and Web.

## Development Workflow

- Edit `.dart` files only with the Edit/Write tools, never with shell scripts: the project is
  on a 9p mount, and the Dart analysis server and the PostToolUse hook only see Edit/Write changes.
- Each task phase ends with `scripts/check.sh` (analyzer, tests, language check). On failure,
  read `.dev/logs/analyze-latest.log`, `.dev/logs/test-latest.log` or
  `.dev/logs/language-latest.log`, explain the root cause, then fix.
- Stop and report to the user after three failed rounds on the same problem.
- Every commit runs, in the pre-commit hook, every check item that applies to what it changes
  (documents are `.md` files, code is every other file; the integration tests of Principle II
  are code items). An item whose kinds the commit leaves unchanged carries the parent tree's
  recorded success, and only when the checked content is identical to the committed tree;
  otherwise it runs. The hook cancels the commit when an item that runs fails. Manual runs of
  `scripts/check.sh` and the GitHub checks run every item. The result of every check item is
  reported to GitHub when the commit is pushed.
- `develop` and `main` accept changes only through pull requests whose required checks (every
  local check item and the GitHub checks) are green; merges are made on GitHub. A feature MUST
  NOT add a wrapper without its integration test.
- Before merging a branch into `develop`: update `specs/architecture.md` when the feature
  changes what it describes, and commit a `docs/SESSION_LOG.md` note (Done / Status / Next)
  on the branch.
- Every file in the repository is written in English. Only conversation with the user is in
  Traditional Chinese.

## Dual Design Documents

Every feature directory, bug fixes included, contains two design documents next to the Spec Kit
artifacts:

- `legacy-design.md`, from `.specify/templates/overrides/legacy-design-template.md`, written from
  the spec without copying `plan.md` (background, at least two options, component / flow / class
  Mermaid diagrams);
- `format-comparison.md`, from `format-comparison-template.md`, recording how the two formats
  differ and, after implementation, which one predicted the actual changes better.

Spec Kit artifacts are authoritative for implementation. A bug-fix spec may keep both documents
short. Dropping or changing this requirement is an amendment to this constitution.

Rationale: the two formats catch different gaps (a second, independently written design and a
recorded comparison make omissions visible); the transition period (002, 003, 004) and 005 showed
enough value for the owner to adopt the practice permanently on 2026-11-23.

## Governance

- This constitution overrides other guidance. `CLAUDE.md` holds the operational details
  (commands, hooks, paths) and the architecture conventions; it references these principles
  instead of repeating them.
- Amendments are made with `/speckit-constitution`, require the user's approval, and update
  the Sync Impact Report and the version: MAJOR for removing or redefining a principle,
  MINOR for adding a principle or section, PATCH for wording.
- `/speckit-plan` checks the gates of every principle; `/speckit-analyze` reports violations.

**Version**: 2.3.0 | **Ratified**: 2026-11-20 | **Last Amended**: 2026-12-02
