#!/usr/bin/env bash
# The check item list (020 research D1, data-model.md "Check item"): every check, in the order
# scripts/check.sh runs them, where it runs, what GitHub requires and how its output is kept.
# scripts/check.sh, the GitHub workflow (.github/workflows/checks.yml), the reporter and the
# branch protection all read this list; a new check is added here once.
#
# Fields (one item per line, separated by |):
#   name      kebab-case; reported as local/<name> and ci/<name>
#   where     local | ci | both | ci-pr-develop (own GitHub job for pull requests into develop)
#   required  local | ci | both | none: which of local/<name>, ci/<name> GitHub requires
#   changes   documents | code | both: the kinds of change the item checks (021 data-model.md
#             "Check item"; documents are .md files, code is every other file). In the pre-commit
#             hook, an item whose kinds a commit leaves unchanged carries the parent tree's
#             recorded success instead of running (scripts/check.sh)
#   output    stream (the command writes its own log) | tee (printed and saved by check.sh)
#             | capture (saved by check.sh, printed on failure)
#   log       file name under .dev/logs/
#   command   run from the repository root; "builtin <name>" is computed by scripts/check.sh
#
# Usage: scripts/check_items.sh --list | --ci-json | --required develop|main
#   --list      the items, tab-separated: name where required changes log output command; an item
#               whose changes is not documents, code or both fails the listing, named on stderr
#   --ci-json   a JSON array of the names that run in the workflow's matrix (where ci or both)
#   --required  the contexts GitHub requires on develop or main (local/<name>, then ci/<name>)
# FIN_CHART_CHECK_ITEMS replaces the list with a file in the same format (tests only).
set -uo pipefail

items() {
  if [ -n "${FIN_CHART_CHECK_ITEMS:-}" ]; then
    cat "$FIN_CHART_CHECK_ITEMS"
    return
  fi
  cat <<'ITEMS'
analyze|both|both|code|stream|analyze-latest.log|bash scripts/analyze.sh
test|both|both|code|stream|test-latest.log|bash scripts/test.sh --no-timing
test-timing|local|local|code|stream|test-timing-latest.log|bash scripts/test.sh --timing-only
consistency|both|both|both|stream|consistency-latest.log|bash scripts/test.sh --consistency
language|both|both|both|stream|language-latest.log|bash scripts/check_language.sh
language-check-tests|both|both|code|capture|language-check-tests-latest.log|bash scripts/test_check_language.sh
emulator-script-tests|both|both|code|capture|emulator-tests-latest.log|bash scripts/test_emulator.sh
device-script-tests|both|both|code|capture|android-device-tests-latest.log|bash scripts/test_android_device.sh
integration-script-tests|both|both|code|capture|integration-script-tests-latest.log|bash scripts/test_integration_test.sh
git-hook-tests|both|both|code|capture|git-hooks-tests-latest.log|bash scripts/test_git_hooks.sh
check-report-tests|both|both|code|capture|check-report-tests-latest.log|bash scripts/test_check_report.sh
release-script-tests|both|both|code|capture|release-script-tests-latest.log|bash scripts/test_release.sh
added-checks-time|local|local|code|stream|added-checks-time-latest.log|builtin added-checks-time
flutter-version|both|both|code|capture|flutter-version-latest.log|bash scripts/check_flutter_version.sh
github-settings|local|local|code|capture|github-settings-latest.log|bash scripts/github_protection.sh --check
github-releases|local|local|code|capture|github-releases-latest.log|bash scripts/release.sh check
integration-device|local|local|code|tee|integration-device-latest.log|bash scripts/integration_test.sh --device-only
integration-web|local|local|code|tee|integration-web-latest.log|bash scripts/integration_test.sh --web-only
session-log|ci-pr-develop|ci|documents|capture|session-log-latest.log|bash dev_config/git/hooks/check_session_log.sh
ITEMS
}

case "${1:-}" in
  --list)
    listing="$(items)" || exit 1
    status=0
    while IFS='|' read -r name where required changes output log command; do
      [ -n "$name" ] || continue
      case "$changes" in
        documents | code | both) ;;
        *)
          echo "[check_items] item $name: changes must be documents, code or both, not '$changes'" >&2
          status=1
          continue
          ;;
      esac
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$where" "$required" "$changes" "$log" "$output" "$command"
    done <<< "$listing"
    exit "$status"
    ;;
  --ci-json)
    sep=''
    printf '['
    while IFS='|' read -r name where _; do
      case "$where" in
        ci | both)
          printf '%s"%s"' "$sep" "$name"
          sep=','
          ;;
      esac
    done < <(items)
    printf ']\n'
    ;;
  --required)
    # The contexts GitHub requires on a branch (020 contract C4): local/<name> first, then ci/<name>.
    branch="${2:-}"
    case "$branch" in develop | main) ;; *)
      echo "Usage: scripts/check_items.sh --required develop|main" >&2
      exit 2
      ;;
    esac
    while IFS='|' read -r name _where required _; do
      case "$required" in local | both) echo "local/$name" ;; esac
    done < <(items)
    while IFS='|' read -r name where required _; do
      [ "$branch" = main ] && [ "$where" = ci-pr-develop ] && continue
      case "$required" in ci | both) echo "ci/$name" ;; esac
    done < <(items)
    ;;
  *)
    echo "Usage: scripts/check_items.sh --list | --ci-json | --required develop|main" >&2
    exit 2
    ;;
esac
