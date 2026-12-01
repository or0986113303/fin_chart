#!/usr/bin/env bash
# Run the unit and widget tests and save the full output in .dev/logs/.
# Usage: scripts/test.sh [extra flutter test arguments, e.g. test/indicators]
#        scripts/test.sh --no-timing     every test but the timing tests (check item "test")
#        scripts/test.sh --timing-only   the timing tests alone (check item "test-timing")
#
# Without arguments the timing tests (test/**/*_perf_test.dart) run after all
# other tests, on their own and one file at a time, so the load of parallel test
# isolates never decides a timing budget (owner decision 2026-11-29, 018).
# scripts/check.sh runs the two halves as separate items (020 research D1); the
# second writes test-timing-latest.log. With other arguments, flutter test gets
# them unchanged.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

mode=all
case "${1:-}" in
  --no-timing) mode=no-timing; shift ;;
  --timing-only) mode=timing-only; shift ;;
esac
name=test
[ "$mode" = timing-only ] && name=test-timing

stamp="$(date +%Y%m%d-%H%M%S)"
log="$LOG_DIR/$name-$stamp.log"

if [ "$mode" = timing-only ]; then
  mapfile -t perf < <(find test -name '*_perf_test.dart' | sort)
  echo "[test] Timing tests on their own: ${perf[*]}" | tee "$log"
  flutter test --reporter expanded --concurrency=1 "${perf[@]}" 2>&1 | strip_ansi | tee -a "$log"
  status=${PIPESTATUS[0]}
elif [ "$mode" = no-timing ]; then
  mapfile -t rest < <(find test -name '*_test.dart' ! -name '*_perf_test.dart' | sort)
  flutter test --reporter expanded "${rest[@]}" 2>&1 | strip_ansi | tee "$log"
  status=${PIPESTATUS[0]}
elif [ "$#" -gt 0 ]; then
  flutter test --reporter expanded "$@" 2>&1 | strip_ansi | tee "$log"
  status=${PIPESTATUS[0]}
else
  mapfile -t perf < <(find test -name '*_perf_test.dart' | sort)
  mapfile -t rest < <(find test -name '*_test.dart' ! -name '*_perf_test.dart' | sort)
  flutter test --reporter expanded "${rest[@]}" 2>&1 | strip_ansi | tee "$log"
  status=${PIPESTATUS[0]}
  if [ "${#perf[@]}" -gt 0 ]; then
    echo "[test] Timing tests on their own: ${perf[*]}" | tee -a "$log"
    flutter test --reporter expanded --concurrency=1 "${perf[@]}" 2>&1 | strip_ansi | tee -a "$log"
    perf_status=${PIPESTATUS[0]}
    if [ "$status" -eq 0 ]; then
      status=$perf_status
    fi
  fi
fi

cp "$log" "$LOG_DIR/$name-latest.log"
{
  echo "time=$(date '+%Y-%m-%d %H:%M:%S')"
  echo "exit=$status"
  echo "log=.dev/logs/$name-$stamp.log"
} > "$LOG_DIR/$name-latest.status"

# Keep only the 20 most recent logs.
ls -1t "$LOG_DIR"/"$name"-2*.log 2>/dev/null | tail -n +21 | xargs -r rm -f

echo
if [ "$status" -eq 0 ]; then
  echo "[test] All tests passed. Log: .dev/logs/$name-latest.log"
else
  echo "[test] Some tests failed (exit=$status). Failure summary:"
  grep -nE '\[E\]|Some tests failed|Expected:|Actual:|Which:|══╡|The following|Error:' \
    "$LOG_DIR/$name-latest.log" | head -n 60
  echo "[test] Full log: .dev/logs/$name-latest.log"
fi
exit "$status"
