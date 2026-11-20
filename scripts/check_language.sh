#!/usr/bin/env bash
# Fail when a repository text file contains CJK characters: every file is
# written in English (see CLAUDE.md "Response Language"). Tracked and
# untracked-but-not-ignored files are scanned; binary files are skipped.
#
# EXCLUDED narrows feature by feature (specs/001-spec-kit-integration/design.md,
# "Language check"): 002 translates lib/ and test/, 003 moves UI text into
# lib/l10n/*.arb, which stays excluded.
#
# Usage: scripts/check_language.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

EXCLUDED=(
  # Translated in 002-english-source-text; UI text moves to lib/l10n/*.arb in 003.
  'lib/'
  'test/'
  # Generated and upgraded by the specify CLI, not edited here
  # (create-new-feature.sh uses CJK punctuation to probe the locale).
  '.specify/scripts/'
  '.specify/extensions/'
  '.claude/skills/speckit-*'
  'dev_config/claude/skills/speckit-*'
)

# CJK punctuation, ideographs, compatibility ideographs and full-width forms.
pattern='[\x{3000}-\x{303f}\x{3400}-\x{4dbf}\x{4e00}-\x{9fff}\x{f900}-\x{faff}\x{ff00}-\x{ffef}]'

pathspecs=(.)
for path in "${EXCLUDED[@]}"; do
  pathspecs+=(":(exclude)$path")
done

log="$LOG_DIR/language-latest.log"
git grep --untracked -I -n -P "$pattern" -- "${pathspecs[@]}" > "$log"
status=$?

case "$status" in
  1)
    echo "[language] No CJK text found (excluded: ${EXCLUDED[*]})."
    exit 0
    ;;
  0)
    echo "[language] CJK text found; write repository text in English:"
    cut -c1-160 "$log" | head -n 40
    echo "[language] $(wc -l < "$log") line(s) in total. Log: .dev/logs/language-latest.log"
    exit 1
    ;;
  *)
    echo "[language] git grep failed (exit=$status)."
    exit "$status"
    ;;
esac
