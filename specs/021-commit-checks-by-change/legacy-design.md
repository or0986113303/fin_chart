# Commit checks chosen by the kind of change (legacy design format)

- Date: 2026-12-02
- Branch: `021-commit-checks-by-change`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

Every commit runs the whole local check list in the pre-commit hook (020), several minutes with the emulator and Chrome.
A commit of Markdown files only (specs, plans, handoff notes) re-checks code that has not changed. The owner wants such
commits to run only what can fail because of documents, and still have one green result per item for GitHub.

What the owner sees: a documents-only commit finishes in about a minute; the result table lists most items as skipped
with the tree they passed on; pull requests look the same on GitHub.

## Requirements and Constraints

- Functional
  - `.md` files are documents, all else is code (owner decision).
  - Documents-only commit: the language check (under a second, kept whole) + the document-vs-code tests; the rest is
    taken from the parent.
  - Code-only commit: everything.
  - Mixed commit, manual run, GitHub: everything.
  - The document-vs-code tests are one item of their own, run for every commit.
  - No way to ask for a skip.
- Non-functional
  - Documents-only commit under 2 minutes; a full run not noticeably slower.
  - Reports to GitHub and the verifier unchanged.
- Constraints
  - Constitution III: a skipped item must not hide a failure; Constitution 2.2.0 text must be amended first.
  - The hook runs the check without git's repository variables (020); a `git commit -a` uses a temporary index.
  - Results are stored by tree (`.dev/checks/<tree>.tsv`), so "the parent passed" is a lookup.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Classify the commit by changed paths; carry each unaffected item's success from the parent tree's record | Exact: a carried result is a result of identical content; GitHub sees the same contexts | Needs the parent's results on this machine; adds a field to every item |
| B | Test impact analysis: run only the tests whose sources changed | Also speeds up code commits | Dart has no reliable dependency map for tests; the integration tests still run on every code change; much larger |
| C | Light pre-commit (analyzer + language), full check in pre-push | Every commit fast | A pushed commit can fail checks it was committed with; pushes become slow; changes the 020 flow and the reporter |

**Choice**: Option A, because it is the only one that never reports a result for content that was not checked, and it
leaves GitHub, the reporter and the verifier untouched.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph hooks["git hooks"]
    PC["pre-commit<br/>hands over committed and parent trees"]:::changed
    PM["pre-merge-commit"]
  end
  subgraph scripts["check scripts"]
    CK["check.sh<br/>kind → run or carry"]:::changed
    CI["check_items.sh<br/>+ changes field"]:::changed
    CL["check_language.sh<br/>runs on every commit"]
    TS["test.sh<br/>--consistency"]:::changed
  end
  subgraph tests["tests"]
    CT["test/consistency/<br/>readme, check items, integration manifest"]:::new
    TR["test_check_report.sh"]:::changed
    TG["test_git_hooks.sh"]:::changed
  end
  REC[("'.dev/checks/&lt;tree&gt;.tsv'")]
  GH[("GitHub statuses and protection")]
  PM --> PC
  PC --> CK
  CK --> CI
  CK --> CL
  CK --> TS
  TS --> CT
  CK -- "read parent, write committed" --> REC
  REC -- "report_checks.sh (unchanged)" --> GH
  TR -.-> CK
  TG -.-> PC
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["git commit"] --> B["pre-commit: committed tree T,<br/>parent tree P = HEAD^{tree}"]
  B --> C{"T is a tree, P exists,<br/>working tree equals T?"}
  C -- no --> R["run every item"]
  C -- yes --> D["changed paths P → T"]
  D --> E{"kind"}
  E -- both --> R
  E -- "documents / code / none" --> F["for each item"]
  F --> G{"item checks a changed kind?"}
  G -- yes --> RUN["run it"]
  G -- no --> H{"P's record: success?"}
  H -- no --> RUN
  H -- yes --> CARRY["record success:<br/>skipped, passed on tree X"]
  RUN --> W["record result under T"]
  CARRY --> W
  R --> W
  W --> X{"any failure?"}
  X -- yes --> Y["commit cancelled"]
  X -- no --> Z["commit made; pushed later as local/&lt;item&gt;"]
```

### Class diagram (inheritance and dependencies)

The scripts have no classes; the diagram shows the records and how they relate.

```mermaid
classDiagram
  class CheckItem {
    name
    where
    required
    changes : documents | code | both
    output
    log
    command
  }
  class ChangeKind {
    <<enumeration>>
    documents
    code
    both
    none
  }
  class TreeRecord {
    tree
    lines : List~ResultLine~
  }
  class ResultLine {
    item
    state : success | failure
    summary
    time
  }
  class CarriedLine {
    origin tree
  }
  ResultLine <|-- CarriedLine
  TreeRecord *-- ResultLine
  CheckItem ..> ChangeKind : decides run or carry
  CarriedLine --> TreeRecord : names the tree it ran on
```

### Data and persistence

- Item list line: one more field, the kinds an item checks.
- Record line: same four fields; a carried line is `success` with summary
  `skipped: documents only; passed on parent tree <40-hex>`. Its origin is the tree the item really ran on, so a chain of
  documents-only commits still points at the last real run.
- A missing or unreadable parent record means "run". Records stay local; a new clone runs everything once.

## Impact on Existing Code

- `dev_config/git/hooks/pre-commit`: compute and hand over the parent tree.
- `scripts/check.sh`: classification, decision per item, carried lines, the table text.
- `scripts/check_items.sh`: new field; new `consistency` item; `language` marked as checking both kinds.
- `scripts/test.sh`: a consistency mode; the normal test item leaves those tests out.
- Three Dart tests moved to `test/consistency/`; `check_items_test` reads the new field and the README column.
- README check table, CLAUDE.md, architecture, constitution (amendment), branch protection (apply after approval).
- Compatible: existing records are read as before; older records simply lack the new items, which then run.

## Test Plan

- Script tests (throwaway repositories, fake items): each kind; rename across kinds; upper-case `.MD`; parent result
  missing / failed / carried; first commit; merge; amend; untracked file; wrong hand-over; manual run carries nothing;
  `added-checks-time` with one part running.
- Dart: item list fields and new items; README table; protection plan.
- End to end: this branch's own commits (documents-only ones carry, code ones run).

## Open Items

- Whether the extra cases keep `check-report-tests` inside its 20 s budget; if not, the owner decides.
- The constitution amendment wording (owner approval).
- The moment to apply the new branch protection (before the commit that changes the item list).

## Decision Log

- 2026-12-02: the language check stays one item run on every commit (owner decision; splitting it saved under a second).
- 2026-12-02: constitution 2.3.0 approved by the owner; the branch protection gained `local/consistency` and
  `ci/consistency` on `develop` and `main`, applied with the owner's approval before the first commit.
- 2026-12-06: the open item on the budget came true: the first commit's `check-report-tests` took 42 s of 20 s. The
  cause was not the new cases but the 020 cases running `check.sh` on the real repository (slow `git diff` on the
  `/mnt/e` mount); the owner chose to run them on a copy outside any git repository rather than raise the budget. They
  now take 6 to 7 s, and the hook no longer records their fake results under the real tree.
- 2026-12-06: implemented as designed (Option A). A wrong or untrustworthy hand-over (untracked files, a working tree
  other than the committed tree, a parent that is not a tree) runs every item, as the Spec Kit research D2 required.
- 2026-12-06: the verification of pull request #3 failed on a stale merge state in the 020 verifier (read once, before
  waiting for the checks); the owner chose to fix it inside 021: the pull request is read again before every judgement.
