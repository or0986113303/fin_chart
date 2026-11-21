#!/usr/bin/env bash
# Tests for scripts/check_language.sh (contract in
# specs/003-i18n-language-setting/contracts/language-selector.md, "Language check").
#
# Every case runs the real script, with tool/language_scan.dart, in a throwaway git
# repository under a temporary directory, so the project's working tree is never
# touched. The CJK character used by the fixtures is generated at run time, so this
# file itself contains no CJK text and passes the check it tests.
#
# Usage: scripts/test_check_language.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CJK="$(python3 -c 'print(chr(0x6e2c), end="")')"
TAB=$'\t'
RESOURCE='lib/l10n/app_strings_zh_hant.dart'
tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"' EXIT
passed=0
failed=0

# new_repo NAME: create a repository with the scripts under test, a .gitignore for the
# check's own log directory, the text resource with CJK in single-line, multi-line and
# raw strings, and one Dart file without CJK (lib/plain.dart).
new_repo() {
  local dir="$tmp_root/$1"
  mkdir -p "$dir/scripts" "$dir/tool" "$dir/lib/l10n"
  cp "$here/check_language.sh" "$here/_env.sh" "$dir/scripts/"
  cp "$here/../tool/language_scan.dart" "$dir/tool/"
  printf '.dev/\n' > "$dir/.gitignore"
  printf "const title = '%s';\nconst multi = '''\n%s\n''';\nconst raw = r'%s\\\\';\n" \
    "$CJK" "$CJK" "$CJK" > "$dir/$RESOURCE"
  printf "String plain() => 'plain';\n" > "$dir/lib/plain.dart"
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
run_case "1 CJK in strings of the text resource passes" 0 "$d" \
  "[language] No CJK text outside text resources (text resources: $RESOURCE; excluded:"

d="$(new_repo resource-comment)"
printf '// %s\n' "$CJK" >> "$d/$RESOURCE"
run_case "2 CJK in a comment of the text resource fails" 1 "$d" "$RESOURCE:6: CJK in comment"

d="$(new_repo resource-interpolation)"
printf "final a = '\${b%s}';\n" "$CJK" >> "$d/$RESOURCE"
run_case "3 CJK in \${ } of the text resource fails" 1 "$d" "$RESOURCE:6: CJK in code"

d="$(new_repo screen-string)"
printf "const label = '%s';\n" "$CJK" >> "$d/lib/plain.dart"
run_case "4 CJK in a string of a screen file fails" 1 "$d" \
  "lib/plain.dart:2: CJK in text (allowed only in text resources)"

d="$(new_repo en-resource)"
printf "const title = '%s';\n" "$CJK" > "$d/lib/l10n/app_strings_en.dart"
run_case "5 CJK in lib/l10n/app_strings_en.dart fails" 1 "$d" \
  "lib/l10n/app_strings_en.dart:1: CJK in text"

d="$(new_repo test-file)"
mkdir -p "$d/test"
printf "void main() => print('%s');\n" "$CJK" > "$d/test/a_test.dart"
run_case "6 CJK in a test file fails" 1 "$d" "test/a_test.dart:1: CJK in text"

d="$(new_repo plain-comment)"
printf '// %s\n' "$CJK" >> "$d/lib/plain.dart"
run_case "7 CJK in a comment of another Dart file fails" 1 "$d" "lib/plain.dart:2: CJK in comment"

d="$(new_repo identifier)"
printf 'var x%s = 1;\n' "$CJK" >> "$d/lib/plain.dart"
run_case "8 CJK in an identifier fails" 1 "$d" "lib/plain.dart:2: CJK in code"

d="$(new_repo non-dart)"
mkdir -p "$d/docs"
printf 'note %s\n' "$CJK" > "$d/docs/notes.md"
run_case "9 CJK in a non-Dart file fails" 1 "$d" "docs/notes.md:1:"

d="$(new_repo allowlist-recreated)"
printf '# note %s\n' "$CJK" > "$d/scripts/language_allowlist.txt"
run_case "10 a re-created allow list with CJK fails" 1 "$d" "scripts/language_allowlist.txt:1:"

d="$(new_repo allowlist-tolerates-nothing)"
printf "const label = '%s';\n" "$CJK" > "$d/lib/ui.dart"
printf "lib/ui.dart%sconst label = '%s';\n" "$TAB" "$CJK" > "$d/scripts/language_allowlist.txt"
run_case "11 an allow list entry no longer tolerates a line" 1 "$d" "lib/ui.dart:1: CJK in text"

d="$(new_repo excluded-paths)"
mkdir -p "$d/.specify/scripts"
printf 'echo %s\n' "$CJK" > "$d/.specify/scripts/probe.sh"
run_case "12 CJK in an excluded Spec Kit path passes" 0 "$d"

echo "[language-check tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
