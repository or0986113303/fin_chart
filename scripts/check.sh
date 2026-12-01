#!/usr/bin/env bash
# Full check: every local item of scripts/check_items.sh, in order (020 research D1, contract
# K1–K5): analyzer, tests, timing tests, language check, the script tests, the time budget of the
# 014 script tests, the Flutter version pin and the integration tests on the Android emulator and
# in headless Chrome. The pre-commit hook runs it for every commit; the work is done only when
# all items pass.
# Every item runs even after a failing one, except the two integration items, which are shown as
# "not run" (the result is a failure anyway, and they need minutes and the emulator).
# Afterwards it prints the assertion report (scripts/assertion_report.sh) and the lock file
# report (scripts/lock_report.sh): information for review only, never part of the result.
#
# Usage: scripts/check.sh [--fix]          every local item (--fix: the analyzer item fixes first)
#        scripts/check.sh --only <item>    one item (the GitHub workflow runs each item this way)
#        scripts/check.sh --list           the items (scripts/check_items.sh --list)
#
# Budgets (full runs only, measured on the owner's machine): added-checks-time sums
# integration-script-tests and git-hook-tests (FIN_CHART_ADDED_CHECKS_BUDGET, default 20 s, 014);
# check-report-tests has its own (FIN_CHART_CHECK_REPORT_BUDGET, default 20 s, 020 research D10).
# github-settings exiting 3 means GitHub could not be reached: "not verified", not a failure
# (020 FR-014). Tests only: FIN_CHART_LOG_DIR (log folder), FIN_CHART_CHECK_REPORTS=0 (no reports),
# FIN_CHART_CHECK_ITEMS (see scripts/check_items.sh).
set -uo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$dir/.." && pwd)"
log_dir="${FIN_CHART_LOG_DIR:-$root/.dev/logs}"
mkdir -p "$log_dir"

fix=()
only=''
while [ "$#" -gt 0 ]; do
  case "$1" in
    --fix) fix=(--fix) ;;
    --only)
      only="${2:-}"
      shift
      ;;
    --list)
      bash "$dir/check_items.sh" --list
      exit 0
      ;;
    *)
      echo "Usage: scripts/check.sh [--fix] | --only <item> | --list" >&2
      exit 2
      ;;
  esac
  shift
done

names=() logs=() outputs=() commands=()
while IFS=$'\t' read -r name where _required log output command; do
  case "$where" in local | both) ;; *) continue ;; esac
  names+=("$name") logs+=("$log") outputs+=("$output") commands+=("$command")
done < <(bash "$dir/check_items.sh" --list)

index_of() {
  local i
  for i in "${!names[@]}"; do
    [ "${names[$i]}" = "$1" ] && { echo "$i"; return 0; }
  done
  return 1
}

declare -A seconds=()
results=()
failed=0

# run_item INDEX: runs one item from the repository root; sets $item_status and $item_seconds.
run_item() {
  local i="$1" command="${commands[$1]}" log="$log_dir/${logs[$1]}" start=$SECONDS
  [ "${names[$i]}" = analyze ] && [ "${#fix[@]}" -gt 0 ] && command="$command --fix"
  case "${outputs[$i]}" in
    stream)
      (cd "$root" && bash -c "$command")
      item_status=$?
      ;;
    tee)
      (cd "$root" && bash -c "$command") 2>&1 | tee "$log"
      item_status=${PIPESTATUS[0]}
      ;;
    *)
      (cd "$root" && bash -c "$command") > "$log" 2>&1
      item_status=$?
      if [ "$item_status" -ne 0 ]; then
        cat "$log"
      fi
      ;;
  esac
  item_seconds=$((SECONDS - start))
  seconds[${names[$i]}]=$item_seconds
}

# record_result INDEX STATUS [NOTE]: adds the table line of an item that ran.
record_result() {
  local name="${names[$1]}" note="${3:-}"
  if [ "$2" -eq 0 ]; then
    results+=("$name: passed$note")
  elif [ "$2" -eq 3 ] && [ "$name" = github-settings ]; then
    results+=("$name: not verified (GitHub could not be reached; check again with scripts/report_checks.sh --run)")
  else
    results+=("$name: FAILED -> .dev/logs/${logs[$1]}$note")
    failed=1
  fi
}

# added_checks_time INDEX: the 014 budget over the two script-test items that ran before it.
added_checks_time() {
  local total=$((${seconds[integration-script-tests]:-0} + ${seconds[git-hook-tests]:-0}))
  local budget="${FIN_CHART_ADDED_CHECKS_BUDGET:-20}"
  local status=0
  [ "$total" -le "$budget" ] || status=1
  echo "[check] added checks time: $total s of $budget s" > "$log_dir/${logs[$1]}"
  record_result "$1" "$status" " ($total s of $budget s)"
}

run_and_record() {
  local i="$1" note=''
  if [ "${commands[$i]}" = "builtin added-checks-time" ]; then
    added_checks_time "$i"
    return
  fi
  run_item "$i"
  local status=$item_status
  if [ -z "$only" ] && [ "${names[$i]}" = check-report-tests ]; then
    local budget="${FIN_CHART_CHECK_REPORT_BUDGET:-20}"
    if [ "$status" -eq 0 ] && [ "$item_seconds" -gt "$budget" ]; then
      status=1
      note=" (over its budget: $item_seconds s of $budget s)"
    fi
  fi
  record_result "$i" "$status" "$note"
}

if [ -n "$only" ]; then
  if ! i="$(index_of "$only")"; then
    echo "[check] Unknown item: $only (see scripts/check.sh --list)" >&2
    exit 2
  fi
  if [ "${commands[$i]}" = "builtin added-checks-time" ]; then
    for part in integration-script-tests git-hook-tests; do
      j="$(index_of "$part")" && run_item "$j"
    done
  fi
  run_and_record "$i"
else
  for i in "${!names[@]}"; do
    case "${names[$i]}" in
      integration-device | integration-web)
        if [ "$failed" -ne 0 ]; then
          results+=("${names[$i]}: not run (an earlier item failed)")
          continue
        fi
        ;;
    esac
    run_and_record "$i"
  done
fi

if [ -z "$only" ] && [ "${FIN_CHART_CHECK_REPORTS:-1}" != 0 ]; then
  # Report only: its exit code is not part of the result.
  echo
  bash "$dir/assertion_report.sh"
  assertions_summary="$(head -n 1 "$log_dir/assertions-latest.log" 2> /dev/null)"
  assertions_summary="${assertions_summary#\[assertions\] }"
  echo
  bash "$dir/lock_report.sh"
  lock_summary="$(head -n 1 "$log_dir/lock-latest.log" 2> /dev/null)"
  lock_summary="${lock_summary#\[lock\] }"
fi

echo
echo "===== Check results ====="
printf '%s\n' "${results[@]}"
if [ -z "$only" ] && [ "${FIN_CHART_CHECK_REPORTS:-1}" != 0 ]; then
  echo "assertions: report only (${assertions_summary%[.:]}) -> .dev/logs/assertions-latest.log"
  echo "lock file: report only (${lock_summary%[.:]}) -> .dev/logs/lock-latest.log"
fi

[ "$failed" -eq 0 ]
