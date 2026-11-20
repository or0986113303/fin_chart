#!/usr/bin/env bash
# Full check: analyzer + tests + language check. Run after every change;
# the work is done only when all of them pass.
# Usage: scripts/check.sh [--fix]
set -uo pipefail
dir="$(dirname "${BASH_SOURCE[0]}")"

bash "$dir/analyze.sh" "$@"
analyze_status=$?
bash "$dir/test.sh"
test_status=$?
bash "$dir/check_language.sh"
language_status=$?

result() {
  if [ "$1" -eq 0 ]; then echo passed; else echo "FAILED -> $2"; fi
}

echo
echo "===== Check results ====="
echo "analyze:  $(result $analyze_status .dev/logs/analyze-latest.log)"
echo "test:     $(result $test_status .dev/logs/test-latest.log)"
echo "language: $(result $language_status .dev/logs/language-latest.log)"

[ $analyze_status -eq 0 ] && [ $test_status -eq 0 ] && [ $language_status -eq 0 ]
