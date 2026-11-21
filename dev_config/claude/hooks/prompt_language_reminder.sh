#!/usr/bin/env bash
# UserPromptSubmit hook: adds a one-line reminder of the reply language to the
# context of every turn (stdout with exit code 0 is added by Claude Code).
# Contract: specs/004-dev-guardrails/contracts/guardrails.md ("Prompt reminder").
echo 'Reminder (CLAUDE.md "Response Language"): reply to the user in Traditional Chinese, including short messages between tool calls; keep code, commands, paths and identifiers as they are.'
exit 0
