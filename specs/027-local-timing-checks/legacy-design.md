# Timing Checks Run Locally Only (legacy design format)

- Date: 2026-12-08
- Branch: `027-local-timing-checks`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec without copying from
> `plan.md`; kept short, as allowed for a small change.

## Background and Goals

The timing tests' GitHub run (`ci/test-timing`) is informational, varies on shared runners and has left recent pull
requests "unstable" without new information, since the required local run had passed. The paint-time cases of the chart
painter run inside the regular test run, where load made one of them fail once. Goal: timing tests only on the owner's
machine, reported as before; the paint cases in the quiet timing run.

## Requirements and Constraints

- No GitHub job for the timing tests; the local run and its required report unchanged; every other item unchanged.
- The paint cases keep budgets and assertions; they leave the regular run.
- Constraint: the item list drives the local run, the GitHub matrix, the reports and the protection; consistency tests
  compare them with the workflow and the README; no assertion may be loosened.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Mark the item local-only in the item list; rename the paint test file to the timing suffix | One field and one rename; every consumer follows the list | The timing cases no longer run anywhere on GitHub |
| B | Keep the GitHub job but let it never fail (`continue-on-error`) | Keeps a GitHub run | The failed status still shows; still slow; a second rule outside the list |

**Choice**: Option A.

## Design

```mermaid
flowchart LR
  L["Item list: test-timing where=local"]:::changed --> C["Local check run<br/>(pre-commit)"]
  L --> M["GitHub matrix (--ci-json)<br/>no ci/test-timing"]:::changed
  L --> R["Required checks<br/>local/test-timing (unchanged)"]
  C --> P["push: local/test-timing reported"]
  T["candle_chart_paint_perf_test.dart"]:::changed --> C
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

## Impact on Existing Code

`scripts/check_items.sh`, the renamed test file, `test/consistency/check_items_test.dart` (assert the new setting),
`README.md` check table, `CLAUDE.md` test layout.

## Test Plan

Consistency tests for the item list and the README table; list the files of the regular and the timing run; the full
check.

## Decision Log

- 2026-12-08: owner's request; both parts in one feature.
- 2026-12-08 (implemented): option A as designed; two assertions added to the consistency tests, none changed; the
  workflow untouched (its matrix comes from the item list). Alone, 011's Fibonacci case uses 642 us of its 2 000 us.
