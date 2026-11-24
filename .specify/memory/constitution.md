<!--
Sync Impact Report
- Version change: 1.0.1 -> 1.1.0 (MINOR: section materially redefined)
- Modified principles: none
- Added sections: Dual Design Documents (replaces Transition Period)
- Removed sections: Transition Period (completed by 002, 003 and 004; 005 continued it by the owner's
  decision of 2026-11-21; on 2026-11-23 the owner adopted writing both formats permanently from 006 on)
- Templates: .specify/templates/overrides/plan-template.md, tasks-template.md,
  legacy-design-template.md and format-comparison-template.md now refer to "Dual Design Documents"
  (updated right after this amendment); CLAUDE.md "Spec-Driven Workflow" likewise.
- Deferred items: none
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
- Logic (indicator calculations, parsing, state changes) lives where it can be tested without
  the UI or the network: pure functions, `MarketRepository` fakes, `ChangeNotifier` state.
- A change that cannot be tested automatically states how it was verified instead.

Rationale: the analyzer and test suite are the only reliable proof that a change works.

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

**Version**: 1.1.0 | **Ratified**: 2026-11-20 | **Last Amended**: 2026-11-23
