#!/usr/bin/env bash
# Tests for scripts/check_language.sh (contracts in
# specs/002-english-source-text/contracts/language-check.md and
# specs/003-i18n-language-setting/contracts/language-selector.md).
#
# Every case runs the real script in a throwaway git repository under a temporary
# directory, so the project's working tree is never touched. The CJK character used
# by the fixtures is generated at run time, so this file itself contains no CJK text
# and passes the check it tests.
#
# Usage: scripts/test_check_language.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CJK="$(python3 -c 'print(chr(0x6e2c), end="")')"
TAB=$'\t'
tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"' EXIT
passed=0
failed=0

# new_repo NAME: create a repository with the scripts under test, a .gitignore for the
# check's own log directory, one file with a tolerated line (lib/ui.dart), one file
# without CJK (lib/plain.dart), and an allow list with the single matching entry.
new_repo() {
  local dir="$tmp_root/$1"
  mkdir -p "$dir/scripts" "$dir/lib" "$dir/tool"
  cp "$here/check_language.sh" "$here/_env.sh" "$dir/scripts/"
  cp "$here/../tool/language_scan.dart" "$dir/tool/"
  printf '.dev/\n' > "$dir/.gitignore"
  printf "const label = 'A%s';\n" "$CJK" > "$dir/lib/ui.dart"
  printf "String plain() => 'plain';\n" > "$dir/lib/plain.dart"
  printf "# fixture allow list\nlib/ui.dart%sconst label = 'A%s';\n" "$TAB" "$CJK" \
    > "$dir/scripts/language_allowlist.txt"
  git -C "$dir" init -q
  printf '%s' "$dir"
}

# run_case NAME EXPECTED_EXIT DIR [TEXT]: run the check in DIR and assert its exit code
# and, when TEXT is given, that its output contains TEXT.
run_case() {
  local name="$1" expected="$2" dir="$3" needle="${4:-}" out status
  out="$(bash "$dir/scripts/check_language.sh" 2>&1)"
  status=$?
  if [ "$status" -eq "$expected" ] && { [ -z "$needle" ] || grep -qF -- "$needle" <<< "$out"; }; then
    echo "PASS $name"
    passed=$((passed + 1))
  else
    echo "FAIL $name: exit $status, expected $expected${needle:+ with output containing '$needle'}"
    printf '%s\n' "$out" | head -n 20 | sed 's/^/    /'
    failed=$((failed + 1))
  fi
}

d="$(new_repo clean)"
run_case "1 clean repository with a tolerated line" 0 "$d"

d="$(new_repo comment-in-tolerated-file)"
printf '// %s\n' "$CJK" >> "$d/lib/ui.dart"
run_case "2 CJK comment in a file with a tolerated line" 1 "$d" "lib/ui.dart:2:"

d="$(new_repo comment-in-plain-file)"
printf '// %s\n' "$CJK" >> "$d/lib/plain.dart"
run_case "3 CJK comment in a file without tolerated lines" 1 "$d" "lib/plain.dart:2:"

d="$(new_repo new-string)"
printf "const other = 'B%s';\n" "$CJK" >> "$d/lib/ui.dart"
run_case "4 new CJK string not in the allow list" 1 "$d" "lib/ui.dart:2:"

d="$(new_repo edited-tolerated-line)"
printf "const label = 'A%s'; // %s\n" "$CJK" "$CJK" > "$d/lib/ui.dart"
run_case "5 tolerated line edited" 1 "$d" "lib/ui.dart:1:"

d="$(new_repo stale-entry)"
printf "const label = 'A';\n" > "$d/lib/ui.dart"
run_case "6 stale entry" 1 "$d" "stale"

d="$(new_repo no-tab)"
printf "lib/ui.dart const other = '%s';\n" "$CJK" >> "$d/scripts/language_allowlist.txt"
run_case "7 malformed entry without a tab" 1 "$d" "no tab"

d="$(new_repo cjk-only-in-allow-list)"
printf '# note %s\n' "$CJK" >> "$d/scripts/language_allowlist.txt"
run_case "8 CJK only in the allow list file (excluded path)" 0 "$d"

d="$(new_repo path-outside)"
printf "docs/notes.md%s%s\n" "$TAB" "$CJK" >> "$d/scripts/language_allowlist.txt"
run_case "9 entry path outside lib/ and test/" 1 "$d" "not under lib/ or test/"

d="$(new_repo content-without-cjk)"
printf "lib/plain.dart%sString plain() => 'plain';\n" "$TAB" >> "$d/scripts/language_allowlist.txt"
run_case "10 entry content without a CJK character" 1 "$d" "no CJK character"

d="$(new_repo duplicate-entry)"
printf "lib/ui.dart%sconst label = 'A%s';\n" "$TAB" "$CJK" >> "$d/scripts/language_allowlist.txt"
run_case "11 duplicate entry" 1 "$d" "duplicate"

# Text resource: CJK is allowed only in string literal content.
RESOURCE='lib/l10n/app_strings_zh_hant.dart'
new_resource_repo() {
  local dir
  dir="$(new_repo "$1")"
  mkdir -p "$dir/lib/l10n"
  printf "const title = '%s';\nconst multi = '''\n%s\n''';\n" "$CJK" "$CJK" > "$dir/$RESOURCE"
  printf '%s' "$dir"
}

d="$(new_resource_repo resource-text)"
run_case "12 CJK in strings of the text resource passes" 0 "$d"

d="$(new_resource_repo resource-comment)"
printf '// %s\n' "$CJK" >> "$d/$RESOURCE"
run_case "13 CJK in a comment of the text resource fails" 1 "$d" "$RESOURCE:5: CJK in comment"

d="$(new_resource_repo resource-interpolation)"
printf "final a = '\${b%s}';\n" "$CJK" >> "$d/$RESOURCE"
run_case "14 CJK in \${ } of the text resource fails" 1 "$d" "$RESOURCE:5: CJK in code"

d="$(new_resource_repo other-file-text)"
printf "const other = '%s';\n" "$CJK" > "$d/lib/l10n/app_strings_en.dart"
run_case "15 CJK in a string of another Dart file fails" 1 "$d" \
  "lib/l10n/app_strings_en.dart:1: CJK in text (allowed only in text resources)"

echo "[language-check tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
