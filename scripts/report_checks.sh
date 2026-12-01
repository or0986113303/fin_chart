#!/usr/bin/env bash
# Reports the local check results of commits to GitHub (020 research D4, contract R1-R6): one
# commit status per line of the commit tree's record in .dev/checks/<tree>.tsv, with context
# local/<item>, state success / failure and the summary as description (at most 140 characters;
# nothing else from the logs leaves the machine). A commit whose tree has no record gets no
# status, so GitHub shows its required local checks as missing.
#
# Usage: scripts/report_checks.sh <rev>...               report the recorded results of commits
#        scripts/report_checks.sh --after-push <sha>...  as the pre-push hook starts it: waits until
#                                                        each commit is on GitHub, records the push
#                                                        time, reports, then starts the verifier
#        scripts/report_checks.sh --run <rev>            with <rev> checked out and a clean working
#                                                        tree: run every local item (no stop after a
#                                                        failure), record and report
#
# Exit codes: 0 reported (or nothing to report), 1 a GitHub call failed (the unsent pairs are in
# .dev/logs/report-latest.status), 2 usage, or --run without a clean checkout of <rev>.
# Environment (tests): FIN_CHART_GH [gh], FIN_CHART_LOG_DIR, FIN_CHART_CHECKS_DIR,
# FIN_CHART_REPORT_WAIT [120 s], FIN_CHART_REPORT_POLL [2 s], FIN_CHART_VERIFY_SCRIPT
# [scripts/verify_pr_checks.sh].
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"
if [ -z "${FIN_CHART_GH:-}" ] && [ -d "$HOME/.local/bin" ]; then
  PATH="$HOME/.local/bin:$PATH"
fi
gh_bin="${FIN_CHART_GH:-gh}"
log_dir="${FIN_CHART_LOG_DIR:-$root/.dev/logs}"
checks_dir="${FIN_CHART_CHECKS_DIR:-$root/.dev/checks}"
verify_script="${FIN_CHART_VERIFY_SCRIPT:-$here/verify_pr_checks.sh}"
mkdir -p "$log_dir" "$checks_dir"

usage() {
  echo "Usage: scripts/report_checks.sh <rev>... | --after-push <sha>... | --run <rev>" >&2
  exit 2
}

# repo_slug: owner/name of origin on github.com.
repo_slug() {
  git -C "$root" remote get-url origin 2> /dev/null |
    sed -nE 's#^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)([^/]+/[^/]+)/?$#\2#p' |
    sed -E 's#\.git$##'
}

mode=report
case "${1:-}" in
  --after-push) mode=after-push; shift ;;
  --run) mode=run; shift ;;
  -h | --help | '') usage ;;
esac
[ "$#" -gt 0 ] || usage

repo="$(repo_slug)"
if [ -z "$repo" ]; then
  echo "[report] origin is not a GitHub repository; nothing reported" >&2
  exit 2
fi

if [ "$mode" = run ]; then
  [ "$#" -eq 1 ] || usage
  want="$(git -C "$root" rev-parse --verify --quiet "$1^{commit}")" || usage
  if [ "$(git -C "$root" rev-parse HEAD)" != "$want" ] || ! git -C "$root" diff --quiet HEAD ||
    [ -n "$(git -C "$root" ls-files --others --exclude-standard)" ]; then
    echo "[report] --run needs a clean working tree with $1 checked out (commit or stash the changes first)" >&2
    exit 2
  fi
  FIN_CHART_RUN_ALL=1 bash "$here/check.sh"
fi

out="$(mktemp)"
trap 'rm -f "$out"' EXIT
unsent=()
status=0

# wait_visible SHA: polls GitHub until it has the commit (GitHub refuses statuses before).
wait_visible() {
  local waited=0 limit="${FIN_CHART_REPORT_WAIT:-120}" poll="${FIN_CHART_REPORT_POLL:-2}"
  while ! "$gh_bin" api "repos/$repo/commits/$1" > /dev/null 2>&1; do
    if [ "$waited" -ge "$limit" ]; then
      return 1
    fi
    sleep "$poll"
    waited=$((waited + poll))
  done
}

for rev in "$@"; do
  sha="$(git -C "$root" rev-parse --verify --quiet "$rev^{commit}")" || {
    echo "[report] $rev: not a commit" >> "$out"
    status=1
    continue
  }
  if [ "$mode" = after-push ]; then
    pushed_at="$(date -u +%s)"
    if ! wait_visible "$sha"; then
      echo "[report] ${sha:0:12}: not on GitHub after ${FIN_CHART_REPORT_WAIT:-120} s; nothing sent" >> "$out"
      unsent+=("$sha:all")
      status=1
      continue
    fi
    # Only a head GitHub has is recorded for the verifier: a refused push (a protected branch)
    # must not become the "newest head" the verifier waits for.
    (
      flock 9
      printf '%s\t%s\n' "$sha" "$pushed_at" >> "$checks_dir/pushes.tsv"
    ) 9>> "$checks_dir/pushes.lock"
  fi
  record="$checks_dir/$(git -C "$root" rev-parse "$sha^{tree}").tsv"
  if [ ! -s "$record" ]; then
    echo "[report] ${sha:0:12}: no local results for its tree (run scripts/report_checks.sh --run $rev)" >> "$out"
    continue
  fi
  while IFS=$'\t' read -r item state summary _time; do
    [ -n "$item" ] || continue
    if "$gh_bin" api -X POST "repos/$repo/statuses/$sha" -f "context=local/$item" -f "state=$state" \
      -f "description=${summary:0:140}" > /dev/null 2>&1; then
      echo "[report] ${sha:0:12} local/$item: $state" >> "$out"
    else
      echo "[report] ${sha:0:12} local/$item: NOT SENT" >> "$out"
      unsent+=("$sha:$item")
      status=1
    fi
  done < "$record"
done

cat "$out"
# Written through temporary files renamed into place: two reporters never leave half a file (R6).
cp "$out" "$log_dir/report-latest.log.$$" && mv "$log_dir/report-latest.log.$$" "$log_dir/report-latest.log"
{
  echo "time=$(date '+%Y-%m-%d %H:%M:%S')"
  echo "exit=$status"
  echo "unsent=${unsent[*]:-}"
} > "$log_dir/report-latest.status.$$" && mv "$log_dir/report-latest.status.$$" "$log_dir/report-latest.status"

if [ "$mode" = after-push ]; then
  branch="$(git -C "$root" symbolic-ref --quiet --short HEAD 2> /dev/null || true)"
  if [ -n "$branch" ]; then
    setsid nohup bash "$verify_script" --branch "$branch" > /dev/null 2>&1 < /dev/null &
  fi
fi
exit "$status"
