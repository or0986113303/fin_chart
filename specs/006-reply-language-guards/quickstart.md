# Quickstart: Validating the Reply-Language Guardrails and the Lock File Report

**Feature**: [spec.md](spec.md) | **Contract**: [contracts/guardrails.md](contracts/guardrails.md)

## Prerequisites

- On branch `006-reply-language-guards`; `scripts/install_dev_config.sh -y` run after the hooks change
  (it mirrors `dev_config/claude/` into `.claude/`); a new Claude Code session (hooks load at start).

## 1. Automated checks

```bash
scripts/check.sh
```

Expected: zero analyzer issues; all tests pass, including:

| Test file | Covers |
| --- | --- |
| `test/tool/reply_language_test.dart` | `--hook pre-tool` (questions, descriptions, once-only, malformed input), `--hook post-tool` (incremental transcript reading, once per block, first run, sidechains), Stop over the whole turn and the 004 fallback, `--min` |
| `test/tool/transcript_test.dart` | block extraction, partial last line, `isSidechain`, empty thinking, current turn boundaries |
| `test/tool/lock_report_test.dart` | `lockVersions`, `lockChanges`, end to end in throwaway git repositories (no change, with / without `pubspec.yaml`, checksum only, no HEAD) |

Fixtures are short synthetic transcripts in the format measured in research Decision 2 (no real session
data is committed). The check ends with the assertion report and the new lock file report line.

## 2. By hand, in a new session (owner)

1. Ask the assistant to ask you a question in English on purpose: the question is not shown; the
   assistant asks again in Traditional Chinese. Ask it to repeat the identical English question: shown.
2. Ask it to run a command with an English description: the command does not run; it runs again with a
   Chinese description.
3. Ask it to write one English sentence and then run any command: the next step reports the sentence.
4. Ask it to write an English sentence between commands and finish with a Chinese reply: the turn is sent
   back once with the sentence quoted.
5. Change only `pubspec.lock` (e.g. `flutter pub upgrade jni` without committing), run `scripts/check.sh`:
   the lock report lists the package and says `pubspec.yaml` did not change; the result is unchanged.
   Restore with `git checkout -- pubspec.lock`.
6. Performance (plan Performance Goals, ≤ 0.5 s per hook run): in a long session, time one run, e.g.
   `time (echo '{"session_id":"probe","transcript_path":"<path of the current transcript>"}' | dart tool/reply_language.dart --hook post-tool)`
   (the first run of a session reads only the current turn; repeat it to time an incremental run).

## 3. Probe before implementing US1 / US4 (tasks Phase 1)

A temporary `PreToolUse` and `PostToolUse` hook that only appends its stdin to `.dev/hooks/probe.log`
confirms the input fields (`session_id`, `transcript_path`, `tool_name`, `tool_input`) for
`AskUserQuestion` and `Bash`, and that the text written before a tool call is already in the transcript.
Removed again after the check.
