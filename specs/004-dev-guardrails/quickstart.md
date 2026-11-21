# Quickstart: Development Guardrails

Feature: `specs/004-dev-guardrails/` | Interfaces: [contracts/guardrails.md](contracts/guardrails.md)

Validation scenarios that show the feature works; the automated tests cover the details.

## Prerequisites

- On branch `004-dev-guardrails` with the implementation in place.
- `scripts/install_dev_config.sh -y` has run, so `.claude/settings.json` contains the new hooks
  (`grep -c 'UserPromptSubmit\|"Stop"' .claude/settings.json` prints 2).

## 1. Automated checks (all stories)

```bash
scripts/check.sh
```

Expected: the four checks pass; the output contains the assertion report and the result line
`assertions: report only (...) -> .dev/logs/assertions-latest.log`. `scripts/test.sh test/tool` runs the new
tests on their own.

## 2. Reply check by hand (US1, SC-001, SC-002)

```bash
printf 'The plan is ready and all checks passed; next step is tasks.\n' > .dev/reply-en.md
dart tool/reply_language.dart --file .dev/reply-en.md        # send back (english), exit 1
printf 'Done.\n' > .dev/reply-short.md
dart tool/reply_language.dart --file .dev/reply-short.md     # pass (tooShort), exit 0
echo '{"stop_hook_active":true,"last_assistant_message":"The plan is ready and all checks passed."}' \
  | bash dev_config/claude/hooks/stop_reply_language.sh       # no output
echo '{"stop_hook_active":false,"last_assistant_message":"The plan is ready and all checks passed."}' \
  | bash dev_config/claude/hooks/stop_reply_language.sh       # {"decision":"block",...}
rm .dev/reply-en.md .dev/reply-short.md
```

A Chinese sample is checked by the unit tests (the repository contains no CJK outside the text resource).

## 3. Reply check in a session (US1, acceptance scenarios 1 and 2)

In a new Claude Code session (hooks are read at start), ask the assistant to answer one question in English
only. Expected: the English reply is followed by a rewrite in Traditional Chinese in the same turn, and the
turn ends (no second send-back). `/hooks` lists the `UserPromptSubmit` and `Stop` hooks.

## 4. Assertion report (US2, SC-003, SC-004, SC-005)

On the feature branch with no test changes:

```bash
time scripts/assertion_report.sh
```

Expected: `[assertions] None changed, removed or skipped since develop (...)` and a time well under 2 s.
Then, without committing, change one `expect` argument in a test file and add `skip: true` to one `test`
call, run the report again, and expect one `changed assertion` block and one `skip added test case` block
naming those files and lines; revert with `git checkout -- <file>`. The throwaway repository tests in
`test/tool/assertion_report_test.dart` cover removed assertions, removed test cases, skipped groups, `skip` in
comments and strings, deleted files, renames, comments, `develop` / `main` and a missing `develop` branch.

On `develop` (`git switch develop`, `scripts/assertion_report.sh`, `git switch 004-dev-guardrails`):
`[assertions] On develop: no feature branch to compare.`

## 5. Written conventions (US3, SC-006)

```bash
grep -n 'analyzable\|own run\|scratchpad' CLAUDE.md
```

Expected: the three rules, each with its reason, in the places named in the contract.
