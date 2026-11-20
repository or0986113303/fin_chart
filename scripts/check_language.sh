#!/usr/bin/env bash
# Fail when a repository text file contains CJK characters: every file is
# written in English (see CLAUDE.md "Response Language"). Tracked and
# untracked-but-not-ignored files are scanned; binary files are skipped.
#
# User-visible text that stays Chinese until localization (feature 003) is
# tolerated line by line through scripts/language_allowlist.txt: an entry is
# "path<TAB>trimmed line". A CJK line passes only when its path and trimmed
# content match an entry. Entries that match no line (stale), malformed and
# duplicate entries fail the check, so the list can only shrink.
# Contract: specs/002-english-source-text/contracts/language-check.md
# Allow list format: specs/002-english-source-text/data-model.md
#
# Usage: scripts/check_language.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

ALLOWLIST='scripts/language_allowlist.txt'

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
trap 'rm -f "$hits"' EXIT

git grep --untracked -I -n -P "$pattern" -- "${pathspecs[@]}" > "$hits"
status=$?
if [ "$status" -gt 1 ]; then
  echo "[language] git grep failed (exit=$status)."
  exit "$status"
fi

python3 - "$ALLOWLIST" "$hits" "$log" "${EXCLUDED[*]}" <<'PY'
import re
import sys

allow_path, hits_path, log_path, excluded = sys.argv[1:5]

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

violations = []
matched = set()
tolerated = 0
with open(hits_path, encoding='utf-8', errors='replace') as fh:
    for raw in fh:
        raw = raw.rstrip('\n')
        path, _, content = raw.split(':', 2)
        key = (path, content.strip())
        if key in entries:
            matched.add(key)
            tolerated += 1
        else:
            violations.append(raw)

for (path, content), n in sorted(entries.items(), key=lambda item: item[1]):
    if (path, content) not in matched:
        problems.append(
            f'allow list line {n}: stale entry, matches no line: {path}\t{content}')

with open(log_path, 'w', encoding='utf-8') as fh:
    for line in violations + problems:
        fh.write(line + '\n')

if not violations and not problems:
    print(f'[language] No CJK text outside the allow list '
          f'({tolerated} tolerated lines, {len(entries)} allow list entries; '
          f'excluded: {excluded}).')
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
