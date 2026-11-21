#!/usr/bin/env bash
# Fail when a repository text file contains CJK characters: every file is
# written in English (see CLAUDE.md "Response Language"). Tracked and
# untracked-but-not-ignored files are scanned; binary files are skipped.
#
# Dart files are classified by tool/language_scan.dart: every CJK character is
# in a comment, in text (string literal content) or in code. Text is accepted
# only in the text resources listed below; comments and code never.
# Non-Dart files fail on any CJK line.
#
# Until feature 003 finishes moving the user-visible text, the remaining lines
# are tolerated through scripts/language_allowlist.txt: an entry is
# "path<TAB>trimmed line". A reported line passes only when its path and
# trimmed content match an entry. Entries that match no reported line (stale),
# malformed and duplicate entries fail the check, so the list can only shrink.
# Contracts: specs/003-i18n-language-setting/contracts/language-selector.md,
# specs/002-english-source-text/contracts/language-check.md (allow list)
#
# Usage: scripts/check_language.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

ALLOWLIST='scripts/language_allowlist.txt'

# Files in which CJK is allowed in string literal content only.
TEXT_RESOURCES=(
  'lib/l10n/app_strings_zh_hant.dart'
)

EXCLUDED=(
  # Holds the tolerated user-visible text itself.
  "$ALLOWLIST"
  # Generated and upgraded by the specify CLI, not edited here
  # (create-new-feature.sh uses CJK punctuation to probe the locale).
  '.specify/scripts/'
  '.specify/extensions/'
  '.claude/skills/speckit-*'
  'dev_config/claude/skills/speckit-*'
)

# CJK punctuation, ideographs, compatibility ideographs and full-width forms.
# The same ranges are used for the allow list validation below.
pattern='[\x{3000}-\x{303f}\x{3400}-\x{4dbf}\x{4e00}-\x{9fff}\x{f900}-\x{faff}\x{ff00}-\x{ffef}]'

pathspecs=(.)
for path in "${EXCLUDED[@]}"; do
  pathspecs+=(":(exclude)$path")
done

log="$LOG_DIR/language-latest.log"
hits="$(mktemp)"
scan="$(mktemp)"
trap 'rm -f "$hits" "$scan"' EXIT

git grep --untracked -I -n -P "$pattern" -- "${pathspecs[@]}" > "$hits"
status=$?
if [ "$status" -gt 1 ]; then
  echo "[language] git grep failed (exit=$status)."
  exit "$status"
fi

# Classify the CJK lines of Dart candidates (one scanner run for all files).
mapfile -t dart_files < <(cut -d: -f1 "$hits" | grep '\.dart$' | sort -u)
if [ "${#dart_files[@]}" -gt 0 ]; then
  resource_args=()
  for path in "${TEXT_RESOURCES[@]}"; do
    resource_args+=(--text-resource "$path")
  done
  dart tool/language_scan.dart "${resource_args[@]}" "${dart_files[@]}" > "$scan"
  status=$?
  if [ "$status" -gt 1 ]; then
    echo "[language] tool/language_scan.dart failed (exit=$status)."
    exit "$status"
  fi
fi

python3 - "$ALLOWLIST" "$hits" "$scan" "$log" "${EXCLUDED[*]}" \
  "${TEXT_RESOURCES[*]}" <<'PY'
import re
import sys

allow_path, hits_path, scan_path, log_path, excluded, resources = sys.argv[1:7]

RANGES = [(0x3000, 0x303F), (0x3400, 0x4DBF), (0x4E00, 0x9FFF),
          (0xF900, 0xFAFF), (0xFF00, 0xFFEF)]
CJK = re.compile('[' + ''.join(chr(a) + '-' + chr(b) for a, b in RANGES) + ']')

problems = []  # allow list problems: malformed, duplicate, stale
entries = {}   # (path, content) -> allow list line number

try:
    with open(allow_path, encoding='utf-8') as fh:
        allow_lines = fh.read().split('\n')
except FileNotFoundError:
    allow_lines = []

for n, line in enumerate(allow_lines, 1):
    if not line.strip() or line.startswith('#'):
        continue
    if '\t' not in line:
        problems.append(f'allow list line {n}: malformed entry (no tab)')
        continue
    path, content = line.split('\t', 1)
    if not path:
        rule = 'empty path'
    elif not content:
        rule = 'empty content'
    elif not path.startswith(('lib/', 'test/')):
        rule = 'path not under lib/ or test/'
    elif not CJK.search(content):
        rule = 'content has no CJK character'
    else:
        rule = None
    if rule:
        problems.append(f'allow list line {n}: malformed entry ({rule})')
        continue
    key = (path, content)
    if key in entries:
        problems.append(
            f'allow list lines {entries[key]} and {n}: duplicate entry')
        continue
    entries[key] = n

# Reported lines: every CJK line of a non-Dart file, and the lines the scanner
# reports for Dart files (text in a text resource is not reported).
lines = {}      # (path, line) -> content, from git grep
reported = []   # (path, line, description)
with open(hits_path, encoding='utf-8', errors='replace') as fh:
    for raw in fh:
        path, line, content = raw.rstrip('\n').split(':', 2)
        lines[(path, line)] = content
        if not path.endswith('.dart'):
            reported.append((path, line, None))
with open(scan_path, encoding='utf-8') as fh:
    for raw in fh:
        location, _, description = raw.rstrip('\n').partition(': ')
        path, _, line = location.rpartition(':')
        reported.append((path, line, description))

violations = []
matched = set()
tolerated = 0
for path, line, description in reported:
    content = lines.get((path, line), '')
    key = (path, content.strip())
    if key in entries:
        matched.add(key)
        tolerated += 1
    elif description:
        violations.append(f'{path}:{line}: {description}: {content.strip()}')
    else:
        violations.append(f'{path}:{line}:{content}')

for (path, content), n in sorted(entries.items(), key=lambda item: item[1]):
    if (path, content) not in matched:
        problems.append(
            f'allow list line {n}: stale entry, matches no line: {path}\t{content}')

with open(log_path, 'w', encoding='utf-8') as fh:
    for line in violations + problems:
        fh.write(line + '\n')

if not violations and not problems:
    print(f'[language] No CJK text outside text resources and the allow list '
          f'(text resources: {resources}; {tolerated} tolerated lines, '
          f'{len(entries)} allow list entries; excluded: {excluded}).')
    sys.exit(0)

if violations:
    print('[language] CJK text found; write repository text in English '
          f'(or, for user-visible text only, see {allow_path}):')
    for line in violations[:40]:
        print(line[:160])
if problems:
    print(f'[language] Problems in {allow_path}:')
    for line in problems[:40]:
        print(line[:160])
print(f'[language] {len(violations)} line(s) and {len(problems)} allow list '
      'problem(s) in total. Log: .dev/logs/language-latest.log')
sys.exit(1)
PY
