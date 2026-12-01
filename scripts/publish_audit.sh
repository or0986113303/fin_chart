#!/usr/bin/env bash
# Audit before publishing a repository (020 research D11, contract A1-A4): scans every blob
# reachable from any ref and every author / committer of every commit for what must not become
# public:
#   - private key headers, GitHub / AWS / Slack / OpenAI-style tokens, password / secret / token /
#     api key assignments with a literal value (only the first 4 characters of a value are shown);
#   - files named .env, *.jks, *.keystore, key.properties, google-services.json;
#   - author and committer addresses that are not GitHub noreply addresses.
# Nothing is changed and nothing is sent anywhere.
#
# Usage: scripts/publish_audit.sh                 audit this repository (every ref)
#        scripts/publish_audit.sh --repo <path|URL>  audit a fresh mirror clone of another
#                                                    repository: every ref it serves, pull
#                                                    request refs included
# Exit codes: 0 nothing found, 1 findings (listed), 2 usage or the clone failed.
set -uo pipefail

repo_dir="$(pwd)"
work=''
cleanup() { [ -n "$work" ] && rm -rf "$work"; }
trap cleanup EXIT
if [ "${1:-}" = --repo ]; then
  [ -n "${2:-}" ] || { echo "Usage: scripts/publish_audit.sh [--repo <path|URL>]" >&2; exit 2; }
  work="$(mktemp -d)"
  if ! git clone -q --mirror "$2" "$work/mirror.git" 2> "$work/err"; then
    echo "[audit] could not clone $2: $(head -n 1 "$work/err")" >&2
    exit 2
  fi
  repo_dir="$work/mirror.git"
elif [ "$#" -gt 0 ]; then
  echo "Usage: scripts/publish_audit.sh [--repo <path|URL>]" >&2
  exit 2
fi
g() { git -C "$repo_dir" "$@"; }
g rev-parse --git-dir > /dev/null 2>&1 || { echo "[audit] not a git repository" >&2; exit 2; }

findings=0
finding() {
  echo "[audit] $*"
  findings=$((findings + 1))
}

# Value patterns: name and extended regular expression (case-sensitive unless noted).
rules=(
  "private key|-----BEGIN [A-Z ]*PRIVATE KEY-----"
  "GitHub token|gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,}"
  "AWS access key|AKIA[0-9A-Z]{16}"
  "Slack token|xox[abprs]-[A-Za-z0-9-]{10,}"
  "API key (sk-)|sk-[A-Za-z0-9_-]{20,}"
)
# Assignments with a literal value, ignoring case: password = "...", api_key: '...', ...
assignment='(password|passwd|secret|api[_-]?key|access[_-]?token)["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"'[:space:]]{6,}["'"'"']'

# first4 TEXT: the first 4 characters of the matched value, never more.
first4() { printf '%s' "${1:0:4}"; }

seen_blobs="$(mktemp)"
trap 'cleanup; rm -f "$seen_blobs"' EXIT
while read -r type object size path; do
  [ "$type" = blob ] && [ -n "${path:-}" ] || continue
  name="${path##*/}"
  case "$name" in
    .env | .env.* | *.jks | *.keystore | key.properties | google-services.json)
      finding "file name: $path (object ${object:0:12})"
      ;;
  esac
  grep -qx "$object" "$seen_blobs" && continue
  echo "$object" >> "$seen_blobs"
  [ "$size" -le 1048576 ] || continue
  content="$(g cat-file -p "$object" 2> /dev/null | tr -d '\0')"
  for rule in "${rules[@]}"; do
    label="${rule%%|*}"
    pattern="${rule#*|}"
    match="$(grep -oE -m 1 -e "$pattern" <<< "$content" | head -n 1)"
    [ -n "$match" ] && finding "$label: $path (object ${object:0:12}), value starts '$(first4 "$match")'"
  done
  match="$(grep -oiE -m 1 -e "$assignment" <<< "$content" | head -n 1)"
  if [ -n "$match" ]; then
    value="$(sed -E "s/^[^:=]*[:=][[:space:]]*[\"']//" <<< "$match")"
    finding "password or secret assignment: $path (object ${object:0:12}), value starts '$(first4 "$value")'"
  fi
done < <(g rev-list --objects --all |
  g cat-file --batch-check='%(objecttype) %(objectname) %(objectsize) %(rest)')

while IFS=$'\t' read -r address; do
  [ -n "$address" ] || continue
  case "$address" in
    *@users.noreply.github.com) ;;
    *)
      local_part="${address%@*}"
      finding "address: $(first4 "$local_part")...@${address#*@} (author or committer, $(g log --all --format='%ae%n%ce' | grep -cxF "$address") times)"
      ;;
  esac
done < <(g log --all --format='%ae%n%ce' | sort -u)

if [ "$findings" -eq 0 ]; then
  echo "[audit] nothing found: $(g rev-list --all | wc -l) commits, $(wc -l < "$seen_blobs") blobs"
  exit 0
fi
echo "[audit] $findings finding(s); resolve them with the owner before publishing"
exit 1
