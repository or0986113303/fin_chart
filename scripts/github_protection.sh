#!/usr/bin/env bash
# Branch protection of develop and main on GitHub (020 research D5, contract P1-P3), built from
# scripts/check_items.sh --required: changes only through pull requests (0 approvals: one
# maintainer), merged only when every required check of the newest commit is green, admins
# included, no force pushes, no deletions. develop requires the branch to be up to date
# (strict), main does not (it only receives develop, research D8).
#
# Usage: scripts/github_protection.sh [--show]   print the planned protection of both branches
#                                                and how GitHub differs; changes nothing
#        scripts/github_protection.sh --apply    set the planned protection (PUT)
#        scripts/github_protection.sh --check    the github-settings check item: exit 0 when
#                                                GitHub has the planned protection, 1 when it
#                                                differs, 3 when GitHub cannot be reached
# Environment (tests): FIN_CHART_GH [gh].
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"
if [ -z "${FIN_CHART_GH:-}" ] && [ -d "$HOME/.local/bin" ]; then
  PATH="$HOME/.local/bin:$PATH"
fi
gh_bin="${FIN_CHART_GH:-gh}"

mode="${1:---show}"
case "$mode" in --show | --apply | --check) ;; *)
  echo "Usage: scripts/github_protection.sh [--show | --apply | --check]" >&2
  exit 2
  ;;
esac

repo="$(git -C "$root" remote get-url origin 2> /dev/null |
  sed -nE 's#^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)([^/]+/[^/]+)/?$#\2#p' |
  sed -E 's#\.git$##')"
if [ -z "$repo" ]; then
  echo "[protection] origin is not a GitHub repository" >&2
  exit 2
fi

# The normalized form GitHub's answer is compared in: strict, sorted contexts, admins enforced,
# pull requests required, force pushes allowed, deletions allowed.
normalize_jq='[(.required_status_checks.strict|tostring), ((.required_status_checks.contexts // [])|sort|join(",")), (.enforce_admins.enabled|tostring), ((.required_pull_request_reviews != null)|tostring), (.allow_force_pushes.enabled|tostring), (.allow_deletions.enabled|tostring)] | join(" ")'

# planned BRANCH: the PUT body of the branch's protection, on one line.
planned() {
  local strict=false contexts=''
  [ "$1" = develop ] && strict=true
  while read -r context; do
    [ -n "$context" ] && contexts="$contexts${contexts:+,}\"$context\""
  done < <(bash "$here/check_items.sh" --required "$1")
  printf '{"required_status_checks":{"strict":%s,"contexts":[%s]},"enforce_admins":true,' "$strict" "$contexts"
  printf '"required_pull_request_reviews":{"required_approving_review_count":0},"restrictions":null,'
  printf '"allow_force_pushes":false,"allow_deletions":false}\n'
}

# planned_normal BRANCH: the planned protection in the normalized form.
planned_normal() {
  local strict=false
  [ "$1" = develop ] && strict=true
  printf '%s %s true true false false\n' "$strict" \
    "$(bash "$here/check_items.sh" --required "$1" | LC_ALL=C sort | paste -sd, -)"
}

# current BRANCH: GitHub's protection in the normalized form; "none" when the branch is not
# protected; fails when GitHub cannot be asked.
current() {
  local out err
  err="$(mktemp)"
  if out="$("$gh_bin" api "repos/$repo/branches/$1/protection" --jq "$normalize_jq" 2> "$err")"; then
    rm -f "$err"
    echo "$out"
    return 0
  fi
  if grep -qiE 'not found|not protected|HTTP 404' "$err"; then
    rm -f "$err"
    echo none
    return 0
  fi
  rm -f "$err"
  return 1
}

# describe BRANCH CURRENT: the differences between CURRENT and the plan, one per line.
describe() {
  local want have
  if [ "$2" = none ]; then
    echo "$1: not protected"
    return
  fi
  read -r -a want <<< "$(planned_normal "$1")"
  read -r -a have <<< "$2"
  [ "${want[0]}" = "${have[0]:-}" ] || echo "$1: strict is ${have[0]:-unset}, planned ${want[0]}"
  local missing extra
  missing="$(comm -23 <(tr ',' '\n' <<< "${want[1]}" | LC_ALL=C sort) <(tr ',' '\n' <<< "${have[1]:-}" | LC_ALL=C sort) | paste -sd' ' -)"
  extra="$(comm -13 <(tr ',' '\n' <<< "${want[1]}" | LC_ALL=C sort) <(tr ',' '\n' <<< "${have[1]:-}" | LC_ALL=C sort) | paste -sd' ' -)"
  [ -z "$missing" ] || echo "$1: required checks missing on GitHub: $missing"
  [ -z "$extra" ] || echo "$1: required on GitHub but not planned: $extra"
  [ "${have[2]:-}" = true ] || echo "$1: admins are not included"
  [ "${have[3]:-}" = true ] || echo "$1: pull requests are not required"
  [ "${have[4]:-}" = false ] || echo "$1: force pushes are allowed"
  [ "${have[5]:-}" = false ] || echo "$1: deletions are allowed"
}

status=0
for branch in develop main; do
  case "$mode" in
    --show)
      echo "$branch: $(planned "$branch")"
      if have="$(current "$branch")"; then
        diff_lines="$(describe "$branch" "$have")"
        echo "${diff_lines:-$branch: GitHub has the planned protection}"
      else
        echo "$branch: GitHub could not be asked for its protection"
      fi
      ;;
    --apply)
      if planned "$branch" | "$gh_bin" api -X PUT "repos/$repo/branches/$branch/protection" --input - > /dev/null; then
        echo "[protection] $branch: protection set"
      else
        echo "[protection] $branch: could not set the protection" >&2
        status=1
      fi
      ;;
    --check)
      if ! have="$(current "$branch")"; then
        echo "[github-settings] GitHub could not be asked for the protection of $branch"
        exit 3
      fi
      diff_lines="$(describe "$branch" "$have")"
      if [ -n "$diff_lines" ]; then
        echo "$diff_lines" | sed 's/^/[github-settings] /'
        status=1
      else
        echo "[github-settings] $branch: GitHub has the planned protection"
      fi
      ;;
  esac
done
exit "$status"
