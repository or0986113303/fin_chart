#!/usr/bin/env bash
# Full check: every local item of scripts/check_items.sh, in order (020 research D1, contract
# K1–K5): analyzer, tests, timing tests, language check, the script tests, the time budget of the
# 014 script tests, the Flutter version pin and the integration tests on the Android emulator and
# in headless Chrome. The pre-commit hook runs it for every commit; the work is done only when
# all items pass.
# Kinds of change (021 contract B, D): when the pre-commit hook hands over the committed tree and
# the parent tree, the commit's kind is derived from the paths that differ (documents are .md
# files, code is every other file): documents only, code only, both or none. An item whose
# "changes" (scripts/check_items.sh) shares no kind with the commit carries the parent tree's
# recorded success, as a success line "skipped: <kind>; passed on parent tree <tree>" naming the
# tree where it ran; an item without a recorded parent success runs. There is no kind, and every
# item runs ("change kind: not determined (<reason>)"), when the committed tree is "none:<reason>",
# either tree is missing or not a tree, the working tree has untracked files or differs from the
# committed tree (021 contract B2). Manual runs, --only and scripts/report_checks.sh --run hand
# nothing over and run every item; no option or other variable chooses a kind (B3).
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
# github-settings and github-releases exiting 3 mean GitHub could not be reached: "not verified",
# not a failure (020 FR-014, 030 contract R4). Tests only: FIN_CHART_LOG_DIR (log folder), FIN_CHART_CHECK_REPORTS=0 (no reports),
# FIN_CHART_CLOCK (a command printing seconds, for item durations), FIN_CHART_CHECKS_DIR (records),
# FIN_CHART_CHECK_ITEMS (see scripts/check_items.sh).
set -uo pipefail
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$dir/.." && pwd)"
log_dir="${FIN_CHART_LOG_DIR:-$root/.dev/logs}"
mkdir -p "$log_dir"

# What the caller hands over is for this run only: the items (some run scripts/check.sh in
# throwaway repositories) must never see it.
handed_tree="${FIN_CHART_RECORD_TREE:-}"
parent_tree="${FIN_CHART_PARENT_TREE:-}"
run_all="${FIN_CHART_RUN_ALL:-}"
unset FIN_CHART_RECORD_TREE FIN_CHART_PARENT_TREE FIN_CHART_RUN_ALL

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

if ! item_list="$(bash "$dir/check_items.sh" --list)"; then
  echo "[check] the item list is invalid (see the message above); nothing was run" >&2
  exit 2
fi
names=() changes_of=() logs=() outputs=() commands=()
while IFS=$'\t' read -r name where _required changes log output command; do
  case "$where" in local | both) ;; *) continue ;; esac
  names+=("$name") changes_of+=("$changes") logs+=("$log") outputs+=("$output") commands+=("$command")
done <<< "$item_list"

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

# now: seconds for item durations; FIN_CHART_CLOCK (a command printing seconds) replaces the
# shell's clock in tests, so budgets are tested without waiting.
now() {
  if [ -n "${FIN_CHART_CLOCK:-}" ]; then
    bash -c "$FIN_CHART_CLOCK"
  else
    echo "$SECONDS"
  fi
}

# run_item INDEX: runs one item from the repository root; sets $item_status and $item_seconds.
run_item() {
  local i="$1" command="${commands[$1]}" log="$log_dir/${logs[$1]}" start
  start="$(now)"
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
  item_seconds=$(($(now) - start))
  seconds[${names[$i]}]=$item_seconds
}

# record_result INDEX STATUS SECONDS [NOTE]: adds the table line of an item that ran and its line
# of the result record (data-model.md "Local result record": item, state, summary, time).
record_result() {
  local name="${names[$1]}" note="${4:-}" summary state now
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  if [ "$2" -eq 0 ]; then
    results+=("$name: passed$note")
    state=success
    summary="passed in $3 s$note"
  elif [ "$2" -eq 3 ] && { [ "$name" = github-settings ] || [ "$name" = github-releases ]; }; then
    # GitHub could not be reached: no record line, so GitHub shows the check missing (FR-014).
    results+=("$name: not verified (GitHub could not be reached; check again with scripts/report_checks.sh --run)")
    return
  else
    results+=("$name: FAILED -> .dev/logs/${logs[$1]}$note")
    failed=1
    state=failure
    summary="failed in $3 s$note; log .dev/logs/${logs[$1]} on the owner's machine"
  fi
  records+=("$(printf '%s\t%s\t%s\t%s' "$name" "$state" "${summary:0:140}" "$now")")
}

records=()
# record_tree: the tree the results belong to, or nothing (with the reason printed) when the
# checked content may differ from it (020 research D4, contract K3). The pre-commit hook hands
# over the tree of the index being committed (FIN_CHART_RECORD_TREE), or "none:<reason>".
record_tree() {
  case "$handed_tree" in
    none:*)
      echo "[check] results not recorded: ${handed_tree#none:}" >&2
      return 1
      ;;
    ?*)
      echo "$handed_tree"
      return 0
      ;;
  esac
  if ! git -C "$root" rev-parse --git-dir > /dev/null 2>&1; then
    echo "[check] results not recorded: not a git repository" >&2
    return 1
  fi
  if ! git -C "$root" diff --quiet || [ -n "$(git -C "$root" ls-files --others --exclude-standard)" ]; then
    echo "[check] results not recorded: the working tree differs from the index (unstaged changes or untracked files); report later with scripts/report_checks.sh --run <rev>" >&2
    return 1
  fi
  git -C "$root" write-tree
}

# write_record: saves the record lines under the tree and keeps the 200 newest records.
write_record() {
  local tree checks_dir="${FIN_CHART_CHECKS_DIR:-$root/.dev/checks}"
  tree="$(record_tree)" || return 0
  mkdir -p "$checks_dir"
  printf '%s\n' "${records[@]}" > "$checks_dir/$tree.tsv.tmp" && mv "$checks_dir/$tree.tsv.tmp" "$checks_dir/$tree.tsv"
  echo "[check] results recorded for tree ${tree:0:12} (reported to GitHub on git push)"
  ls -1t "$checks_dir" | grep -E '^[0-9a-f]{40}\.tsv$' | tail -n +201 | sed "s|^|$checks_dir/|" | xargs -r rm -f
}

# added_checks_time INDEX: the 014 budget over the two script-test items that ran before it.
added_checks_time() {
  local total=$((${seconds[integration-script-tests]:-0} + ${seconds[git-hook-tests]:-0}))
  local budget="${FIN_CHART_ADDED_CHECKS_BUDGET:-20}"
  local status=0
  [ "$total" -le "$budget" ] || status=1
  echo "[check] added checks time: $total s of $budget s" > "$log_dir/${logs[$1]}"
  record_result "$1" "$status" "$total" " ($total s of $budget s)"
}

declare -A ran=()
run_and_record() {
  local i="$1" note=''
  ran[${names[$i]}]=1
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
  record_result "$i" "$status" "$item_seconds" "$note"
}

# Kinds of change (021 research D1-D3, D6, D7; data-model.md "Change kind", "Item decision").
kind=''        # documents | code | both | none; empty: no kind, every item runs
kind_text=''
parent_record=''

# kind_guard: prints why no kind can be trusted for this run (contract B2, research D2), or
# nothing when the handed trees are real trees and the working tree is exactly the committed one.
kind_guard() {
  case "$handed_tree" in
    none:*)
      echo "${handed_tree#none:}"
      return
      ;;
  esac
  if [ -z "$parent_tree" ]; then
    echo 'no parent tree'
  elif [ "$(git -C "$root" cat-file -t "$parent_tree" 2> /dev/null)" != tree ]; then
    echo "the parent ${parent_tree:0:12} is not a tree"
  elif [ "$(git -C "$root" cat-file -t "$handed_tree" 2> /dev/null)" != tree ]; then
    echo "the committed ${handed_tree:0:12} is not a tree"
  elif [ -n "$(git -C "$root" ls-files --others --exclude-standard)" ]; then
    echo 'untracked files in the working tree'
  elif ! git -C "$root" diff --quiet "$handed_tree" -- 2> /dev/null; then
    echo 'the working tree differs from the committed tree'
  fi
}

# determine_kind: sets $kind from the paths that differ between the handed parent and committed
# trees. Without the hand-over it does nothing; when kind_guard names a reason, or the trees cannot
# be compared, it prints the "not determined" line and leaves $kind empty, so every item runs.
determine_kind() {
  local paths path docs=0 code=0 reason
  [ -n "$handed_tree" ] || return 0
  reason="$(kind_guard)"
  if [ -z "$reason" ] &&
    ! paths="$(git -C "$root" diff-tree -r --name-only --no-renames "$parent_tree" "$handed_tree" 2> /dev/null)"; then
    reason='the trees cannot be compared'
  fi
  if [ -n "$reason" ]; then
    echo "[check] change kind: not determined ($reason); every item runs"
    return 0
  fi
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    case "$path" in
      *.md) docs=1 ;;
      *) code=1 ;;
    esac
  done <<< "$paths"
  case "$docs$code" in
    11) kind=both kind_text='documents and code' ;;
    10) kind=documents kind_text='documents only' ;;
    01) kind=code kind_text='code only' ;;
    *) kind=none kind_text='no changes' ;;
  esac
  parent_record="${FIN_CHART_CHECKS_DIR:-$root/.dev/checks}/$parent_tree.tsv"
  echo "[check] change kind: $kind_text (parent tree ${parent_tree:0:12})"
}

# item_needed INDEX: succeeds when the commit changed a kind the item checks (or there is no kind),
# or when it is added-checks-time and one of its parts ran in this run.
item_needed() {
  local changes="${changes_of[$1]}"
  [ -n "$kind" ] || return 0
  case "$kind" in
    both) return 0 ;;
    none) ;;
    *) [ "$changes" = both ] || [ "$changes" = "$kind" ] && return 0 ;;
  esac
  if [ "${commands[$1]}" = "builtin added-checks-time" ] &&
    { [ -n "${ran[integration-script-tests]:-}" ] || [ -n "${ran[git-hook-tests]:-}" ]; }; then
    return 0
  fi
  return 1
}

# carry_result INDEX: adds the carried line and table line when the parent tree's record has a
# success for the item; fails (and adds nothing) otherwise.
carry_result() {
  local name="${names[$1]}" line state summary origin
  [ -f "$parent_record" ] || return 1
  line="$(grep -m 1 "^$name	" "$parent_record")" || return 1
  state="$(cut -f2 <<< "$line")"
  summary="$(cut -f3 <<< "$line")"
  [ "$state" = success ] || return 1
  case "$summary" in
    'skipped: '*'; passed on parent tree '*) origin="${summary##* passed on parent tree }" ;;
    *) origin="$parent_tree" ;;
  esac
  results+=("$name: skipped ($kind_text; passed on parent tree ${origin:0:12})")
  records+=("$(printf '%s\t%s\t%s\t%s' "$name" success "skipped: $kind_text; passed on parent tree $origin" \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)")")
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
  determine_kind
  for i in "${!names[@]}"; do
    if ! item_needed "$i" && carry_result "$i"; then
      continue
    fi
    case "${names[$i]}" in
      integration-device | integration-web)
        # scripts/report_checks.sh --run sets FIN_CHART_RUN_ALL: every item runs (contract R3).
        if [ "$failed" -ne 0 ] && [ -z "$run_all" ]; then
          results+=("${names[$i]}: not run (an earlier item failed)")
          continue
        fi
        ;;
    esac
    run_and_record "$i"
  done
  write_record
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
