<!--
Sync Impact Report
- Version change: 1.1.0 -> 2.0.0 (MAJOR: Principle II redefined; the escape "a change that cannot
  be tested automatically states how it was verified instead" is removed)
- Modified principles: II. Testability First (title unchanged): every requirement, acceptance
  scenario and success criterion verified by an automated test; unreachable code in thin wrappers
  covered by integration tests; manual checks never the only verification
- Added sections: none (one Development Workflow item: integration tests before merging, with a
  transition clause)
- Removed sections: none
- Templates: .specify/templates/overrides/plan-template.md (Constitution Check gate II, wrappers and
  their integration tests) and tasks-template.md (no manual-only validation task) to follow;
  CLAUDE.md "Development Workflow" likewise. Owner's request on 2026-11-27.
- Deferred items: TODO(INTEGRATION_TEST_SCRIPT): the project script that runs `integration_test` on
  the Android emulator, and integration tests for the notification plugin wrapper and the real
  data sources, come with their own feature (`/speckit-specify`).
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
  Flutter SDK, run on the Android emulator by a project script). `plan.md` lists every such
  wrapper and the integration test that covers it.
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
- Integration tests (Principle II) run through their project script before a branch that adds
  or changes a wrapper is merged into `develop`. Transition (2026-11-27): until that script
  exists, a feature MUST NOT add a wrapper without its integration test; the existing parts
  verified only by hand (the notification plugin wrapper, real-data `quickstart.md` steps) are
  brought under integration tests by the feature that introduces the script.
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

**Version**: 2.0.0 | **Ratified**: 2026-11-20 | **Last Amended**: 2026-11-27
