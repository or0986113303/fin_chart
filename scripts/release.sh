#!/usr/bin/env bash
# Releases of fin_chart (030, specs/030-release-tag-versioning/contracts/release-flow.md R2).
# After a merged develop -> main pull request the assistant asks the owner (CLAUDE.md "Releases")
# and runs `publish` on a yes or `decline` on a no. The script never decides by itself.
#
# Usage: scripts/release.sh propose <pr> [--version X.Y.Z]   print the proposal; changes nothing
#        scripts/release.sh publish <pr> [--version X.Y.Z]   build, check and publish the release,
#                                                            record the decision on the pull request
#        scripts/release.sh decline <pr>                     record "no" on the pull request
#        scripts/release.sh pending                          merged develop -> main pull requests
#                                                            without a decision, newest first
#        scripts/release.sh check                            the github-releases check item (read only)
# Exit codes: 0 done, 1 check found differences, 2 usage, 3 GitHub could not be reached,
# 4 refused ("refused: <reason>: <detail>"), 5 failure after something was started (what
# exists is printed), 7 missing tool.
# Environment (tests): FIN_CHART_GH [gh], FIN_CHART_FLUTTER [flutter], FIN_CHART_AAPT2 and
# FIN_CHART_APKSIGNER [newest Android SDK build-tools].
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"
if [ -f "$here/_env.sh" ]; then
  # shellcheck source=scripts/_env.sh
  source "$here/_env.sh" > /dev/null 2>&1 || true
fi
if [ -z "${FIN_CHART_GH:-}" ] && [ -d "$HOME/.local/bin" ]; then
  PATH="$HOME/.local/bin:$PATH"
fi

usage() {
  echo "Usage: scripts/release.sh propose <pr> [--version X.Y.Z] | publish <pr> [--version X.Y.Z]" \
    "| decline <pr> | pending | check" >&2
  exit 2
}

# build_tool NAME: the newest Android SDK build-tools copy of NAME, or nothing.
build_tool() {
  local sdk="${ANDROID_HOME:-$HOME/Android/Sdk}" dir
  dir="$(ls -d "$sdk"/build-tools/*/ 2> /dev/null | sort -V | tail -1)"
  [ -n "$dir" ] && [ -x "$dir$1" ] && echo "$dir$1"
}

gh_bin="${FIN_CHART_GH:-gh}"
flutter_bin="${FIN_CHART_FLUTTER:-flutter}"
aapt2_bin="${FIN_CHART_AAPT2:-$(build_tool aapt2)}"
apksigner_bin="${FIN_CHART_APKSIGNER:-$(build_tool apksigner)}"

# need NAME COMMAND...: exit 7 unless every COMMAND can be run.
need() {
  local name="$1" missing=() tool
  shift
  for tool in "$@"; do
    if [ -z "$tool" ] || ! command -v "$tool" > /dev/null 2>&1; then
      missing+=("${tool:-(not found in the Android SDK build-tools)}")
    fi
  done
  if [ "${#missing[@]}" -gt 0 ]; then
    echo "[release] missing tool for $name: ${missing[*]} (install it or set FIN_CHART_GH / FIN_CHART_FLUTTER /" \
      "FIN_CHART_AAPT2 / FIN_CHART_APKSIGNER)" >&2
    exit 7
  fi
}

# refuse REASON DETAIL: the refusal line, exit 4.
refuse() {
  echo "refused: $1: $2"
  exit 4
}

# unreachable WHAT: exit 3.
unreachable() {
  echo "[release] GitHub could not be reached ($1)" >&2
  exit 3
}

# repo_info: sets repo (owner/name) and repo_url from gh.
repo_info() {
  local line
  line="$("$gh_bin" repo view --json nameWithOwner,url --jq '[.nameWithOwner, .url] | @tsv' 2> /dev/null)" ||
    unreachable "gh repo view"
  IFS=$'\t' read -r repo repo_url <<< "$line"
  [ -n "$repo" ] && [ -n "$repo_url" ] || unreachable "gh repo view gave no repository"
}

# pr_info PR: sets pr_state, pr_base, pr_head, pr_merged_at, pr_sha.
pr_info() {
  local line
  line="$("$gh_bin" pr view "$1" --json state,baseRefName,headRefName,mergedAt,mergeCommit \
    --jq '[.state, .baseRefName, .headRefName, (.mergedAt // "-"), (.mergeCommit.oid // "-")] | @tsv' 2> /dev/null)" ||
    unreachable "gh pr view $1"
  IFS=$'\t' read -r pr_state pr_base pr_head pr_merged_at pr_sha <<< "$line"
}

mode="${1:-}"
[ $# -gt 0 ] && shift
pr=''
version=''
case "$mode" in
  propose | publish | decline)
    [ $# -ge 1 ] && [[ "$1" =~ ^[0-9]+$ ]] || usage
    pr="$1"
    shift
    if [ "$mode" != decline ] && [ $# -ge 1 ]; then
      [ "$1" = --version ] && [ $# -eq 2 ] || usage
      version="$2"
      shift 2
    fi
    [ $# -eq 0 ] || usage
    ;;
  pending | check)
    [ $# -eq 0 ] || usage
    ;;
  *) usage ;;
esac

cd "$root" || exit 2
case "$mode" in
  publish) need "$mode" "$gh_bin" git dart "$flutter_bin" "$aapt2_bin" "$apksigner_bin" ;;
  propose) need "$mode" "$gh_bin" git dart ;;
  *) need "$mode" "$gh_bin" git ;;
esac

marker='<!-- fin_chart-release-decision -->'
version_tag='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
work="$root/.dev/release"
mkdir -p "$work"
worktree=''

# failure MESSAGE: exit 5 after something was started; MESSAGE says what exists.
failure() {
  echo "[release] failed: $1"
  exit 5
}

remove_worktree() {
  if [ -n "$worktree" ]; then
    git worktree remove --force "$worktree" > /dev/null 2>&1 || rm -rf "$worktree"
    git worktree prune > /dev/null 2>&1
    worktree=''
  fi
}
trap remove_worktree EXIT

# fetch: the branches and tags of origin, so merge commits and tags are known locally.
fetch() {
  git fetch -q --tags origin 2> /dev/null || unreachable "git fetch origin"
}

# release_prs: merged develop -> main pull requests whose merge commit contains this script
# (research D8), "number<TAB>merged at<TAB>sha", newest first.
release_prs() {
  local list number at sha
  list="$("$gh_bin" pr list --state merged --base main --head develop --limit 200 \
    --json number,mergedAt,mergeCommit --jq '.[] | [.number, .mergedAt, .mergeCommit.oid] | @tsv' 2> /dev/null)" ||
    unreachable "gh pr list"
  while IFS=$'\t' read -r number at sha; do
    [ -n "$number" ] || continue
    if git cat-file -e "$sha:scripts/release.sh" 2> /dev/null; then
      printf '%s\t%s\t%s\n' "$number" "$at" "$sha"
    fi
  done <<< "$list" | LC_ALL=C sort -t$'\t' -k2,2r
}

# decided PR: whether the pull request has a decision comment.
decided() {
  local bodies
  bodies="$("$gh_bin" pr view "$1" --json comments --jq '.comments[].body' 2> /dev/null)" ||
    unreachable "gh pr view $1 comments"
  grep -qxF "$marker" <<< "$bodies"
}

# release_pr PR: refuses unless PR is a pending merge of develop into main (R2.1, R2.5).
release_pr() {
  pr_info "$1"
  if [ "$pr_state" != MERGED ] || [ "$pr_base" != main ] || [ "$pr_head" != develop ]; then
    refuse notRelease "#$1 is not a merged pull request from develop into main ($pr_state, $pr_head -> $pr_base)"
  fi
  fetch
  git cat-file -e "$pr_sha:scripts/release.sh" 2> /dev/null ||
    refuse notRelease "#$1 was merged before scripts/release.sh existed"
  decided "$1" && refuse decided "#$1 already has a release decision"
  return 0
}

# propose_release: the proposal of the merge commit pr_sha in .dev/release/<tag>/; sets p_version,
# p_tag, p_build, p_kind, p_previous, p_asset, p_title and dir. Prints the refusal and exits 4.
propose_release() {
  local previous='' scratch="$work/.proposal-$pr" tags added out code key value
  previous="$(git tag --merged "$pr_sha" --list 'v*' | grep -E "$version_tag" | sort -V | tail -1)"
  rm -rf "$scratch"
  mkdir -p "$scratch"
  {
    git tag --list 'v*'
    git ls-remote --tags origin 'v*' 2> /dev/null | sed -E 's#.*refs/tags/##; s#\^\{\}$##' || true
  } | sort -u > "$scratch/tags"
  git ls-remote --tags origin > /dev/null 2>&1 || unreachable "git ls-remote origin"
  git ls-tree -d --name-only "$pr_sha" specs/ | sed 's#^specs/##' | grep -E '^[0-9]{3}-' | sort > "$scratch/after"
  if [ -n "$previous" ]; then
    git ls-tree -d --name-only "$previous" specs/ | sed 's#^specs/##' | grep -E '^[0-9]{3}-' | sort > "$scratch/before"
    "$gh_bin" release view "$previous" --json body --jq .body > "$scratch/previous-body" 2> /dev/null ||
      unreachable "gh release view $previous"
  else
    : > "$scratch/before"
  fi
  comm -13 "$scratch/before" "$scratch/after" > "$scratch/added"
  git show "$pr_sha:specs/README.md" > "$scratch/index" 2> /dev/null || : > "$scratch/index"
  local args=(propose --index "$scratch/index" --added "$scratch/added" --tags "$scratch/tags"
    --repo-url "$repo_url" --out "$scratch/out")
  [ -n "$previous" ] && args+=(--previous "$previous" --previous-body "$scratch/previous-body")
  [ -n "$version" ] && args+=(--version "$version")
  out="$(dart "$root/tool/release_plan.dart" "${args[@]}" 2>&1)"
  code=$?
  if [ "$code" -eq 4 ]; then
    echo "$out"
    exit 4
  elif [ "$code" -ne 0 ]; then
    echo "[release] the proposal failed: $out"
    exit 5
  fi
  while IFS='=' read -r key value; do
    case "$key" in
      version) p_version="$value" ;;
      tag) p_tag="$value" ;;
      build) p_build="$value" ;;
      kind) p_kind="$value" ;;
      previous) p_previous="${value:-none}" ;;
      asset) p_asset="$value" ;;
      title) p_title="$value" ;;
    esac
  done < "$scratch/out/proposal.env"
  dir="$work/$p_tag"
  rm -rf "$dir"
  mv "$scratch/out" "$dir"
  rm -rf "$scratch"
}

show_proposal() {
  echo "Release proposal for pull request #$pr (merge ${pr_sha:0:7}, merged $pr_merged_at)"
  echo "version: $p_version"
  echo "build: $p_build"
  echo "tag: $p_tag"
  echo "kind: $p_kind"
  echo "previous: $p_previous"
  echo "asset: $p_asset"
  echo "title: $p_title"
  echo "notes (${dir#"$root"/}/notes.md):"
  sed 's/^/  /' "$dir/notes.md"
}

# comment PR TEXT: the decision comment.
comment() {
  local file="$work/decision-$1.md"
  printf '%s\n%s\n' "$marker" "$2" > "$file"
  "$gh_bin" pr comment "$1" --body-file "$file" > /dev/null 2>&1
}

# check_apk APK: refuses an APK whose version or signer differs from the release (research D6).
check_apk() {
  local badging name code signers
  badging="$("$aapt2_bin" dump badging "$1" 2> /dev/null)"
  name="$(sed -nE "s/^package: .*versionName='([^']*)'.*/\1/p" <<< "$badging" | head -1)"
  code="$(sed -nE "s/^package: .*versionCode='([^']*)'.*/\1/p" <<< "$badging" | head -1)"
  [ "$name" = "$p_version" ] && [ "$code" = "$p_build" ] ||
    refuse apkVersion "the APK has versionName '$name' and versionCode '$code', expected '$p_version' and '$p_build'; nothing was published"
  signers="$("$apksigner_bin" verify --print-certs "$1" 2> /dev/null | grep -E '^Signer #[0-9]+ certificate DN:')"
  [ "$(grep -c . <<< "$signers")" -eq 1 ] && grep -qE 'CN=Android Debug(,|$)' <<< "$signers" ||
    refuse apkSigner "the APK is not signed with the Android debug key only (${signers:-no signer}); nothing was published"
}

# delete_draft: removes the draft release, if any (nothing is published before the final edit).
delete_draft() {
  "$gh_bin" release delete "$p_tag" --yes > /dev/null 2>&1 || true
}

draft_state() {
  "$gh_bin" release view "$p_tag" --json isDraft,assets \
    --jq '[.isDraft, (.assets | length), (.assets[0].name // ""), (.assets[0].size // 0)] | @tsv' 2> /dev/null
}

publish_release() {
  local apk log url state expected
  worktree="$dir/worktree"
  log="$dir/build.log"
  git worktree add -q --detach "$worktree" "$pr_sha" > "$log" 2>&1 ||
    failure "the build worktree could not be created (see ${log#"$root"/}); nothing was published"
  echo "[release] building $p_asset from ${pr_sha:0:7} (log ${log#"$root"/})"
  if ! (cd "$worktree" && "$flutter_bin" build apk --release --build-name "$p_version" \
    --build-number "$p_build" "--dart-define=FIN_CHART_VERSION=$p_version+$p_build") >> "$log" 2>&1 < /dev/null; then
    tail -20 "$log"
    failure "the APK build failed (see ${log#"$root"/}); nothing was published"
  fi
  apk="$dir/$p_asset"
  cp "$worktree/build/app/outputs/flutter-apk/app-release.apk" "$apk" 2> /dev/null ||
    failure "the build produced no app-release.apk; nothing was published"
  remove_worktree
  check_apk "$apk"

  if ! "$gh_bin" release create "$p_tag" --draft --target "$pr_sha" --title "$p_title" \
    --notes-file "$dir/notes.md" "$apk" > /dev/null 2>&1; then
    delete_draft
    failure "the draft release could not be created; the draft was deleted, nothing was published"
  fi
  expected="$(printf 'true\t1\t%s\t%s' "$p_asset" "$(stat -c %s "$apk")")"
  state="$(draft_state)"
  if [ "$state" != "$expected" ]; then
    delete_draft
    failure "the draft did not hold exactly $p_asset (${state:-no answer}); the draft was deleted, nothing was published"
  fi
  if ! "$gh_bin" release edit "$p_tag" --draft=false > /dev/null 2>&1; then
    state="$(draft_state)"
    if [ "${state%%$'\t'*}" = true ]; then
      delete_draft
      failure "publishing the draft failed; the draft was deleted, nothing was published"
    fi
    failure "publishing the draft failed and its state is unknown: check gh release view $p_tag"
  fi
  url="$repo_url/releases/tag/$p_tag"
  git fetch -q --tags origin 2> /dev/null || echo "[release] note: git fetch --tags failed; the tag is on GitHub"
  comment "$pr" "Release decision: $p_tag (build $p_build) $url" ||
    failure "published $url, but the decision comment on #$pr failed; add it with: gh pr comment $pr --body-file .dev/release/decision-$pr.md"
  echo "[release] published $url"
}

# check_releases: the github-releases check item (research D8), read only: every release is
# published and not a pre-release, its tag is in the version form and on the first-parent
# history of main, versions and builds grow along that history, it holds exactly its APK and its
# notes carry the APK notice and the build line. Exit 1 with the differences, 3 when GitHub
# cannot be reached.
check_releases() {
  local list first_parent problems=() rows=() count=0 tag draft pre sha pos body build state n name
  fetch
  list="$("$gh_bin" release list --limit 1000 --json tagName,isDraft,isPrerelease \
    --jq '.[] | [.tagName, .isDraft, .isPrerelease] | @tsv' 2> /dev/null)" || unreachable "gh release list"
  first_parent="$(git rev-list --first-parent --reverse origin/main 2> /dev/null)"
  while IFS=$'\t' read -r tag draft pre; do
    [ -n "$tag" ] || continue
    count=$((count + 1))
    [ "$draft" = true ] && problems+=("$tag: is a draft")
    [ "$pre" = true ] && problems+=("$tag: is a pre-release")
    if ! [[ "$tag" =~ $version_tag ]]; then
      problems+=("$tag: tag not in the form vMAJOR.MINOR.PATCH")
      continue
    fi
    if ! sha="$(git rev-parse -q --verify "refs/tags/$tag^{commit}" 2> /dev/null)"; then
      problems+=("$tag: tag missing")
      continue
    fi
    pos="$(grep -nxF "$sha" <<< "$first_parent" | head -1 | cut -d: -f1)"
    [ -n "$pos" ] || problems+=("$tag: tag is not on the first-parent history of main")
    body="$("$gh_bin" release view "$tag" --json body --jq .body 2> /dev/null)" ||
      unreachable "gh release view $tag"
    grep -qF 'signed with the Android debug key' <<< "$body" ||
      problems+=("$tag: notes lack the debug-signed APK notice")
    build="$(sed -nE 's/.*<!-- fin_chart-release build=([0-9]+) -->.*/\1/p' <<< "$body" | head -1)"
    [ -n "$build" ] || problems+=("$tag: no build line in the notes")
    p_tag="$tag"
    state="$(draft_state)" || unreachable "gh release view $tag"
    IFS=$'\t' read -r _ n name _ <<< "$state"
    [ "$n" = 1 ] && [ "$name" = "fin_chart-$tag-debug-signed.apk" ] ||
      problems+=("$tag: assets are not exactly fin_chart-$tag-debug-signed.apk ($n: ${name:-none})")
    [ -n "$pos" ] && [ -n "$build" ] && rows+=("$(printf '%s\t%s\t%s' "$pos" "$tag" "$build")")
  done <<< "$list"
  local previous='' previous_build=0 highest
  while IFS=$'\t' read -r pos tag build; do
    [ -n "$tag" ] || continue
    if [ -n "$previous" ]; then
      highest="$(printf '%s\n%s\n' "${previous#v}" "${tag#v}" | sort -V | tail -1)"
      if [ "${tag#v}" = "${previous#v}" ] || [ "$highest" != "${tag#v}" ]; then
        problems+=("$tag: version does not grow (after $previous)")
      fi
      [ "$build" -gt "$previous_build" ] ||
        problems+=("$tag: build $build does not grow (after $previous, build $previous_build)")
    fi
    previous="$tag"
    previous_build="$build"
  done < <(printf '%s\n' "${rows[@]}" | sort -n -k1,1)
  if [ "${#problems[@]}" -gt 0 ]; then
    printf 'github-releases: %s\n' "${problems[@]}"
    exit 1
  fi
  echo "github-releases: ok ($count releases)"
}

case "$mode" in
  propose)
    repo_info
    release_pr "$pr"
    propose_release
    show_proposal
    ;;
  publish)
    repo_info
    release_pr "$pr"
    prs="$(release_prs)" || exit $?
    newest="$(head -1 <<< "$prs" | cut -f1)"
    [ "$newest" = "$pr" ] ||
      refuse notNewest "#$pr is not the newest merge of develop into main (#$newest); it may only be declined"
    propose_release
    show_proposal
    publish_release
    ;;
  decline)
    release_pr "$pr"
    comment "$pr" 'Release decision: no' || failure "the decision comment on #$pr failed; nothing was recorded"
    echo "[release] #$pr: no release (recorded on the pull request)"
    ;;
  pending)
    fetch
    prs="$(release_prs)" || exit $?
    while IFS=$'\t' read -r number at sha; do
      [ -n "$number" ] || continue
      decided "$number" || echo "pending: #$number merged $at $sha"
    done <<< "$prs"
    ;;
  check)
    check_releases
    ;;
esac
exit 0
