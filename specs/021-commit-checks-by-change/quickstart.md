# Quickstart: Commit Checks Chosen by the Kind of Change

Every rule of `contracts/commit-checks.md` is covered by automated tests; this page shows how to run them and how the
behaviour looks in daily work. It supplements the tests and is never the only verification.

## Automated verification

```bash
scripts/check.sh --only check-report-tests     # classification, item decision, carried lines (B, D)
scripts/check.sh --only git-hook-tests         # hand-over of the parent tree (H8)
scripts/check.sh --only consistency            # item list, README table, protection plan (L, T, P4)
scripts/check.sh                               # everything, as the hook runs it on a code commit
```

## What a commit shows

- Change only `.md` files and commit: the hook prints the kind (`documents only`, parent tree id), runs
  `language` and `consistency`, and lists every other item as
  `skipped (documents only; passed on parent tree 1a2b3c4d5e6f)`.
- Change a `.dart` file only: every item runs (no current item checks documents only).
- Change both: every item runs, as before this feature.
- Run `scripts/check.sh` by hand: every item runs; nothing is carried.

## Looking at the record

```bash
cat .dev/checks/$(git rev-parse HEAD^{tree}).tsv
```

Carried items are `success` lines whose summary starts with `skipped:` and names the tree on which the item ran.
`git push` reports them as `local/<item>` like any other result.

## Timing (SC-001, SC-002)

The record lines of a documents-only commit carry the seconds of the two items that ran; their sum, plus the hook's own
time printed at the end of the run, is the commit's check time. Compare a code commit's full run with the item times of
the last full run on `develop` before the feature.
