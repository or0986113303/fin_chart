#!/usr/bin/env bash
# Fail when a repository text file contains CJK characters: every file is
# written in English (see CLAUDE.md "Response Language"). Tracked and
# untracked-but-not-ignored files are scanned; binary files are skipped.
#
# Dart files are classified by tool/language_scan.dart: every CJK character is
# in a comment, in text (string literal content) or in code. Text is accepted
# only in the text resources listed below (the Traditional Chinese UI texts);
# comments and code never. Non-Dart files fail on any CJK line.
# Contract: specs/003-i18n-language-setting/contracts/language-selector.md
#
# Usage: scripts/check_language.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

# Files in which CJK is allowed in string literal content only.
TEXT_RESOURCES=(
  'lib/l10n/app_strings_zh_hant.dart'
)

EXCLUDED=(
  # Generated and upgraded by the specify CLI, not edited here
  # (create-new-feature.sh uses CJK punctuation to probe the locale).
  '.specify/scripts/'
  '.specify/extensions/'
  '.claude/skills/speckit-*'
  'dev_config/claude/skills/speckit-*'
)

# CJK punctuation, ideographs, compatibility ideographs and full-width forms;
# tool/language_scan.dart uses the same ranges.
pattern='[\x{3000}-\x{303f}\x{3400}-\x{4dbf}\x{4e00}-\x{9fff}\x{f900}-\x{faff}\x{ff00}-\x{ffef}]'

pathspecs=(.)
for path in "${EXCLUDED[@]}"; do
  pathspecs+=(":(exclude)$path")
done

log="$LOG_DIR/language-latest.log"
hits="$(mktemp)"
trap 'rm -f "$hits"' EXIT

git grep --untracked -I -n -P "$pattern" -- "${pathspecs[@]}" > "$hits"
status=$?
if [ "$status" -gt 1 ]; then
  echo "[language] git grep failed (exit=$status)."
  exit "$status"
fi

# Non-Dart files: every CJK line is a violation.
violations="$(grep -v -E '^[^:]*\.dart:' "$hits")"

# Dart files: one scanner run classifies the CJK of all candidate files.
mapfile -t dart_files < <(cut -d: -f1 "$hits" | grep '\.dart$' | sort -u)
if [ "${#dart_files[@]}" -gt 0 ]; then
  resource_args=()
  for path in "${TEXT_RESOURCES[@]}"; do
    resource_args+=(--text-resource "$path")
  done
  scanned="$(dart tool/language_scan.dart "${resource_args[@]}" "${dart_files[@]}")"
  status=$?
  if [ "$status" -gt 1 ]; then
    echo "[language] tool/language_scan.dart failed (exit=$status)."
    exit "$status"
  fi
  violations="$(printf '%s\n%s' "$violations" "$scanned" | sed '/^$/d')"
fi

printf '%s\n' "$violations" | sed '/^$/d' > "$log"
if [ ! -s "$log" ]; then
  echo "[language] No CJK text outside text resources" \
    "(text resources: ${TEXT_RESOURCES[*]}; excluded: ${EXCLUDED[*]})."
  exit 0
fi

echo '[language] CJK text found; write repository text in English, and' \
  "user-visible Traditional Chinese text only in the strings of ${TEXT_RESOURCES[*]}:"
head -n 40 "$log" | cut -c1-160
echo "[language] $(wc -l < "$log") line(s) in total. Log: .dev/logs/language-latest.log"
exit 1
