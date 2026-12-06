#!/usr/bin/env bash
# Verifies on GitHub what the check flow promises (020 research D14, contract V1-V5), without a
# person: for the open pull request of a branch, every pushed head (from .dev/checks/pushes.tsv)
# whose GitHub checks have finished is judged by tool/verify_checks.dart: every required context
# present (SC-004), ci/* results within 15 minutes of the push (SC-001), local/* reports within
# 60 s (SC-006), and GitHub calling the pull request blocked exactly when a required check is not
# green (SC-005, only on a protected base). The newest head is waited for (every
# FIN_CHART_VERIFY_POLL s, at most FIN_CHART_VERIFY_WAIT s); heads not judged stay for the next
# run. Started detached by scripts/report_checks.sh after every push and by the session start.
# One verifier at a time (.dev/checks/verify.lock); a second one exits at once.
#
# Usage: scripts/verify_pr_checks.sh [--branch <branch>]   (default: the current branch)
#
# Writes .dev/logs/verify-latest.log and verify-latest.status (exit=, failed=), and the judged
# heads to .dev/checks/verified.tsv. Never fails its caller: always exits 0.
# Environment (tests): FIN_CHART_GH [gh], FIN_CHART_LOG_DIR, FIN_CHART_CHECKS_DIR,
# FIN_CHART_VERIFY_TOOL [dart tool/verify_checks.dart], FIN_CHART_VERIFY_WAIT [1200],
# FIN_CHART_VERIFY_POLL [30].
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"
if [ -f "$here/_env.sh" ]; then
  # shellcheck source=/dev/null
  source "$here/_env.sh" > /dev/null 2>&1
fi
if [ -z "${FIN_CHART_GH:-}" ] && [ -d "$HOME/.local/bin" ]; then
  PATH="$HOME/.local/bin:$PATH"
fi
gh_bin="${FIN_CHART_GH:-gh}"
log_dir="${FIN_CHART_LOG_DIR:-$root/.dev/logs}"
checks_dir="${FIN_CHART_CHECKS_DIR:-$root/.dev/checks}"
read -r -a tool <<< "${FIN_CHART_VERIFY_TOOL:-dart $root/tool/verify_checks.dart}"
wait_limit="${FIN_CHART_VERIFY_WAIT:-1200}"
poll="${FIN_CHART_VERIFY_POLL:-30}"
mkdir -p "$log_dir" "$checks_dir"

branch=''
if [ "${1:-}" = --branch ]; then
  branch="${2:-}"
fi
[ -n "$branch" ] || branch="$(git -C "$root" symbolic-ref --quiet --short HEAD 2> /dev/null || true)"

exec 9>> "$checks_dir/verify.lock"
flock -n 9 || exit 0

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
log="$work/log"
failed_heads=()

say() { printf '%s\n' "$*" >> "$log"; }
finish() {
  local code=0
  [ "${#failed_heads[@]}" -eq 0 ] || code=1
  cp "$log" "$log_dir/verify-latest.log.$$" && mv "$log_dir/verify-latest.log.$$" "$log_dir/verify-latest.log"
  {
    echo "time=$(date '+%Y-%m-%d %H:%M:%S')"
    echo "exit=$code"
    echo "failed=${failed_heads[*]:-}"
  } > "$log_dir/verify-latest.status.$$" && mv "$log_dir/verify-latest.status.$$" "$log_dir/verify-latest.status"
  exit 0
}

say "[verify] $(date '+%Y-%m-%d %H:%M:%S') branch ${branch:-?}"
repo="$(git -C "$root" remote get-url origin 2> /dev/null |
  sed -nE 's#^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)([^/]+/[^/]+)/?$#\2#p' |
  sed -E 's#\.git$##')"
if [ -z "$repo" ] || [ -z "$branch" ]; then
  say "[verify] nothing to verify: no GitHub origin or no branch"
  finish
fi

# read_pr: sets pr_number, base, current_head, merge_state and draft from the branch's open pull
# request; fails (with the reason in $pr_error) when GitHub cannot be asked or there is none.
# Called again before every judgement (021 contract V6): GitHub's merge state changes while the
# checks run, so a value read before waiting would judge a green head against a stale BLOCKED.
read_pr() {
  local pr_line
  if ! "$gh_bin" pr list --head "$branch" --state open \
    --json number,baseRefName,headRefOid,mergeStateStatus,isDraft > "$work/pr.json" 2> "$work/err"; then
    pr_error="could not ask GitHub for the pull request of $branch: $(head -n 1 "$work/err")"
    return 1
  fi
  pr_line="$("${tool[@]}" pr "$work/pr.json" 2> /dev/null)"
  if [ -z "$pr_line" ]; then
    pr_error="no open pull request for $branch"
    return 1
  fi
  IFS=$'\t' read -r pr_number base current_head merge_state draft <<< "$pr_line"
}

if ! read_pr; then
  say "[verify] $pr_error"
  finish
fi
say "[verify] pull request #$pr_number into $base, head ${current_head:0:12}, $merge_state"

protected=no
"$gh_bin" api "repos/$repo/branches/$base/protection" > /dev/null 2>&1 && protected=yes
case "$base" in develop | main) bash "$here/check_items.sh" --required "$base" > "$work/required" ;; *) : > "$work/required" ;; esac
touch "$checks_dir/verified.tsv" "$checks_dir/pushes.tsv"

# judge SHA PUSHED: prints the verdict line of one head, or fails when GitHub could not be asked.
# The pull request is read again first, so the merge state belongs to this moment (V6).
judge() {
  read_pr || return 1
  "$gh_bin" api "repos/$repo/commits/$1/status" > "$work/status.json" 2> /dev/null || return 1
  "$gh_bin" api "repos/$repo/commits/$1/check-runs" > "$work/runs.json" 2> /dev/null || return 1
  local current=no
  [ "$1" = "$current_head" ] && current=yes
  "${tool[@]}" head --sha "$1" --required "$work/required" --push-time "$2" \
    --status "$work/status.json" --check-runs "$work/runs.json" --current "$current" \
    --merge-state "$merge_state" --draft "$draft" --protected "$protected"
}

newest="$(tail -n 1 "$checks_dir/pushes.tsv" | cut -f1)"
while IFS=$'\t' read -r sha pushed; do
  [ -n "$sha" ] || continue
  grep -q "^$sha	" "$checks_dir/verified.tsv" && continue
  git -C "$root" merge-base --is-ancestor "$sha" "$current_head" 2> /dev/null ||
    [ "$sha" = "$current_head" ] || continue
  waited=0
  while true; do
    if ! verdict="$(judge "$sha" "$pushed")"; then
      say "[verify] ${sha:0:12}: could not read its checks from GitHub"
      break
    fi
    state="$(cut -f2 <<< "$verdict")"
    if [ "$state" != pending ]; then
      say "[verify] $verdict"
      printf '%s\n' "$verdict" >> "$checks_dir/verified.tsv"
      [ "$state" = fail ] && failed_heads+=("$sha")
      break
    fi
    if [ "$sha" != "$newest" ] || [ "$waited" -ge "$wait_limit" ]; then
      say "[verify] ${sha:0:12}: pending (GitHub checks still running); left for the next run"
      break
    fi
    sleep "$poll"
    waited=$((waited + poll))
  done
done < <(sort -u -k1,1 "$checks_dir/pushes.tsv")
finish
