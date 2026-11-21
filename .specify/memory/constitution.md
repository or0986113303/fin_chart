<!--
Sync Impact Report
- Version change: 1.0.0 -> 1.0.1 (PATCH: wording)
- Modified principles: III. Never Weaken Checks (title unchanged): "narrow
  scripts/check_language.sh exclusions" -> "widen ...". Widening the exclusions is what weakens
  the check; CLAUDE.md already used "widening". Meaning unchanged.
- Added sections: none
- Removed sections: none
- Transition Period: unchanged by the owner's decision on 2026-11-21 (legacy-design.md and
  format-comparison.md are still written), although the third feature (004) has completed it.
- Templates: none affected.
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

## Transition Period

Until three features have completed it (counting from `002`), every feature directory also
contains `legacy-design.md` (from `.specify/templates/overrides/legacy-design-template.md`,
written independently of `plan.md`) and `format-comparison.md` (from
`format-comparison-template.md`). Spec Kit artifacts are authoritative for implementation;
the legacy document exists only for comparison. After the third feature, the comparisons
decide whether the legacy format is dropped, which is an amendment to this constitution.

## Governance

- This constitution overrides other guidance. `CLAUDE.md` holds the operational details
  (commands, hooks, paths) and the architecture conventions; it references these principles
  instead of repeating them.
- Amendments are made with `/speckit-constitution`, require the user's approval, and update
  the Sync Impact Report and the version: MAJOR for removing or redefining a principle,
  MINOR for adding a principle or section, PATCH for wording.
- `/speckit-plan` checks the gates of every principle; `/speckit-analyze` reports violations.

**Version**: 1.0.1 | **Ratified**: 2026-11-20 | **Last Amended**: 2026-11-21
