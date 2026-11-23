#!/usr/bin/env bash
# Full check: analyzer + tests + language check + tests of the language check
# + tests of the emulator and device scripts.
# Run after every change; the work is done only when all of them pass.
# Afterwards it prints the assertion report (scripts/assertion_report.sh) and the
# lock file report (scripts/lock_report.sh): information for review only, never
# part of the result.
# Usage: scripts/check.sh [--fix]
set -uo pipefail
dir="$(dirname "${BASH_SOURCE[0]}")"

bash "$dir/analyze.sh" "$@"
analyze_status=$?
bash "$dir/test.sh"
test_status=$?
bash "$dir/check_language.sh"
language_status=$?
bash "$dir/test_check_language.sh" > "$dir/../.dev/logs/language-check-tests-latest.log" 2>&1
language_tests_status=$?
[ $language_tests_status -eq 0 ] || cat "$dir/../.dev/logs/language-check-tests-latest.log"
bash "$dir/test_emulator.sh" > "$dir/../.dev/logs/emulator-tests-latest.log" 2>&1
emulator_tests_status=$?
[ $emulator_tests_status -eq 0 ] || cat "$dir/../.dev/logs/emulator-tests-latest.log"
bash "$dir/test_android_device.sh" > "$dir/../.dev/logs/android-device-tests-latest.log" 2>&1
device_tests_status=$?
[ $device_tests_status -eq 0 ] || cat "$dir/../.dev/logs/android-device-tests-latest.log"

# Report only: its exit code is not part of the result.
echo
bash "$dir/assertion_report.sh"
assertions_summary="$(head -n 1 "$dir/../.dev/logs/assertions-latest.log" 2>/dev/null)"
assertions_summary="${assertions_summary#\[assertions\] }"
echo
bash "$dir/lock_report.sh"
lock_summary="$(head -n 1 "$dir/../.dev/logs/lock-latest.log" 2>/dev/null)"
lock_summary="${lock_summary#\[lock\] }"

result() {
  if [ "$1" -eq 0 ]; then echo passed; else echo "FAILED -> $2"; fi
}

echo
echo "===== Check results ====="
echo "analyze:  $(result $analyze_status .dev/logs/analyze-latest.log)"
echo "test:     $(result $test_status .dev/logs/test-latest.log)"
echo "language: $(result $language_status .dev/logs/language-latest.log)"
echo "language-check tests: $(result $language_tests_status .dev/logs/language-check-tests-latest.log)"
echo "emulator script tests: $(result $emulator_tests_status .dev/logs/emulator-tests-latest.log)"
echo "device script tests: $(result $device_tests_status .dev/logs/android-device-tests-latest.log)"
echo "assertions: report only (${assertions_summary%[.:]}) -> .dev/logs/assertions-latest.log"
echo "lock file: report only (${lock_summary%[.:]}) -> .dev/logs/lock-latest.log"

[ $analyze_status -eq 0 ] && [ $test_status -eq 0 ] && [ $language_status -eq 0 ] &&
  [ $language_tests_status -eq 0 ] && [ $emulator_tests_status -eq 0 ] && [ $device_tests_status -eq 0 ]
