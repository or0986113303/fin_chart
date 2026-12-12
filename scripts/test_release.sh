#!/usr/bin/env bash
# Tests for scripts/release.sh (030, specs/030-release-tag-versioning/contracts/release-flow.md R2-R4).
#
# Every case runs a copy of the release script and tool/release_plan.dart inside a throwaway git
# repository with a bare "origin" next to it, a develop / main history of merged pull requests
# and a specs/ tree. GitHub, flutter and the Android build tools are fakes (FIN_CHART_GH,
# FIN_CHART_FLUTTER, FIN_CHART_AAPT2, FIN_CHART_APKSIGNER) whose state lives in files under the
# temporary directory: pull requests, comments, releases (with their assets) and the calls made.
# Nothing outside the temporary directory is written.
#
# Usage: scripts/test_release.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"

# The git variables a git hook passes down (GIT_INDEX_FILE, ...) must never reach the throwaway
# repositories (020 research D4).
for name in $(compgen -e | grep '^GIT_'); do
  case "$name" in
    GIT_AUTHOR_* | GIT_COMMITTER_*) ;;
    *) unset "$name" ;;
  esac
done
unset FIN_CHART_GH FIN_CHART_FLUTTER FIN_CHART_AAPT2 FIN_CHART_APKSIGNER

tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"' EXIT
passed=0
failed=0

# expect NAME COMMAND...: one case; passes when COMMAND succeeds.
expect() {
  local name="$1"
  shift
  if "$@"; then
    echo "PASS $name"
    passed=$((passed + 1))
  else
    echo "FAIL $name"
    failed=$((failed + 1))
  fi
}

contains() { grep -qF -- "$2" <<< "$1"; }
lacks() { ! grep -qF -- "$2" <<< "$1"; }

# --- fakes -------------------------------------------------------------------------------------

bin="$tmp_root/bin"
mkdir -p "$bin"

# Fake gh. State in $FAKE_STATE: pr/<n> ("state base head mergedAt sha", tab-separated),
# comments/<n>, release/<tag>/{draft,prerelease,target,title,body,assets/}, fail/<gh-command>
# (that command fails), offline (every call fails), calls (one line per call). Publishing a
# draft creates its tag in $FAKE_ORIGIN, as GitHub does.
cat > "$bin/gh" <<'FAKE'
#!/usr/bin/env bash
s="$FAKE_STATE"
echo "gh $*" >> "$s/calls"
if [ -f "$s/offline" ]; then
  echo "error connecting to api.github.com" >&2
  exit 1
fi
if [ -f "$s/fail/$1-$2" ]; then
  echo "HTTP 502: fake failure of gh $1 $2" >&2
  exit 1
fi
args="$*"
case "$1 $2" in
  "repo view")
    printf '%s\t%s\n' owner/fin_chart https://github.com/owner/fin_chart
    ;;
  "pr view")
    if [ ! -f "$s/pr/$3" ]; then
      echo "GraphQL: Could not resolve to a PullRequest with the number of $3." >&2
      exit 1
    fi
    case "$args" in
      *"--json comments"*) cat "$s/comments/$3" 2> /dev/null || true ;;
      *) cat "$s/pr/$3" ;;
    esac
    ;;
  "pr list")
    for f in "$s"/pr/*; do
      [ -f "$f" ] || continue
      IFS=$'\t' read -r st base head at sha < "$f"
      [ "$st $base $head" = "MERGED main develop" ] && printf '%s\t%s\t%s\n' "$(basename "$f")" "$at" "$sha"
    done
    ;;
  "pr comment")
    n="$3"
    shift 3
    body=''
    while [ $# -gt 0 ]; do
      case "$1" in
        --body-file)
          body="$2"
          shift 2
          ;;
        *) shift ;;
      esac
    done
    mkdir -p "$s/comments"
    cat "$body" >> "$s/comments/$n"
    echo >> "$s/comments/$n"
    ;;
  "release create")
    tag="$3"
    shift 3
    draft=false target='' title='' notes='' assets=()
    while [ $# -gt 0 ]; do
      case "$1" in
        --draft)
          draft=true
          shift
          ;;
        --target | --title | --notes-file)
          case "$1" in
            --target) target="$2" ;;
            --title) title="$2" ;;
            --notes-file) notes="$2" ;;
          esac
          shift 2
          ;;
        *)
          assets+=("$1")
          shift
          ;;
      esac
    done
    d="$s/release/$tag"
    if [ -d "$d" ]; then
      echo "a release with the same tag name already exists: $tag" >&2
      exit 1
    fi
    mkdir -p "$d/assets"
    echo "$draft" > "$d/draft"
    echo false > "$d/prerelease"
    echo "$target" > "$d/target"
    echo "$title" > "$d/title"
    cp "$notes" "$d/body"
    for a in "${assets[@]}"; do
      if [ -f "$s/fail/upload" ]; then
        echo "upload of $(basename "$a") failed" >&2
        exit 1
      fi
      cp "$a" "$d/assets/"
    done
    echo "https://github.com/owner/fin_chart/releases/tag/untagged-1"
    ;;
  "release view")
    d="$s/release/$3"
    if [ ! -d "$d" ]; then
      echo "release not found" >&2
      exit 1
    fi
    case "$args" in
      *"--json body"*) cat "$d/body" ;;
      *"--json isDraft,assets"*)
        names="$(ls "$d/assets")"
        first="$(head -1 <<< "$names")"
        size=0
        [ -n "$first" ] && size="$(stat -c %s "$d/assets/$first")"
        printf '%s\t%s\t%s\t%s\n' "$(cat "$d/draft")" "$(grep -c . <<< "$names")" "$first" "$size"
        ;;
      *) echo "fake gh: unknown release view form: $args" >&2 && exit 64 ;;
    esac
    ;;
  "release edit")
    d="$s/release/$3"
    [ -d "$d" ] || exit 1
    if [[ "$args" == *--draft=false* ]]; then
      echo false > "$d/draft"
      git -C "$FAKE_ORIGIN" tag "$3" "$(cat "$d/target")"
    fi
    ;;
  "release delete")
    rm -rf "$s/release/$3"
    ;;
  "release list")
    for d in "$s"/release/*; do
      [ -d "$d" ] || continue
      printf '%s\t%s\t%s\n' "$(basename "$d")" "$(cat "$d/draft")" "$(cat "$d/prerelease")"
    done
    ;;
  *)
    echo "fake gh: unknown command $*" >&2
    exit 64
    ;;
esac
FAKE

# Fake flutter: records its arguments and the commit it builds, writes the APK (its version
# arguments as text) and a checksum file next to it; fail/flutter makes the build fail.
cat > "$bin/flutter" <<'FAKE'
#!/usr/bin/env bash
s="$FAKE_STATE"
echo "flutter $* | commit=$(git rev-parse HEAD 2> /dev/null) | marker=$(cat build_marker 2> /dev/null)" >> "$s/flutter-calls"
if [ -f "$s/fail/flutter" ]; then
  echo "FAILURE: Build failed with an exception." >&2
  exit 1
fi
name='' code=''
while [ $# -gt 0 ]; do
  case "$1" in
    --build-name)
      name="$2"
      shift 2
      ;;
    --build-number)
      code="$2"
      shift 2
      ;;
    *) shift ;;
  esac
done
out=build/app/outputs/flutter-apk
mkdir -p "$out"
printf 'versionName=%s\nversionCode=%s\n' "$name" "$code" > "$out/app-release.apk"
echo checksum > "$out/app-release.apk.sha1"
FAKE

# Fake aapt2 and apksigner: report the APK's version (or apk-version-name / apk-version-code)
# and the debug signer (or apk-signer).
cat > "$bin/aapt2" <<'FAKE'
#!/usr/bin/env bash
s="$FAKE_STATE"
apk="${*: -1}"
name="$(sed -n 's/^versionName=//p' "$apk")"
code="$(sed -n 's/^versionCode=//p' "$apk")"
[ -f "$s/apk-version-name" ] && name="$(cat "$s/apk-version-name")"
[ -f "$s/apk-version-code" ] && code="$(cat "$s/apk-version-code")"
echo "package: name='com.example.fin_chart' versionCode='$code' versionName='$name' platformBuildVersionName='16'"
echo "application-label:'fin_chart'"
FAKE
cat > "$bin/apksigner" <<'FAKE'
#!/usr/bin/env bash
s="$FAKE_STATE"
signer='C=US, O=Android, CN=Android Debug'
[ -f "$s/apk-signer" ] && signer="$(cat "$s/apk-signer")"
echo "Signer #1 certificate DN: $signer"
echo "Signer #1 certificate SHA-256 digest: 00"
FAKE
chmod +x "$bin"/*

# --- throwaway repositories --------------------------------------------------------------------

g() { git -C "$repo" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false "$@"; }

# index_row NNN-slug CONTENT: a feature row of specs/README.md.
index_row() { printf '| [%s](%s/spec.md) | %s | Implemented |\n' "$1" "$1" "$2"; }

# add_spec NNN-slug CONTENT: a specification directory and its index row, committed on develop.
add_spec() {
  mkdir -p "$repo/specs/$1"
  echo "# $1" > "$repo/specs/$1/spec.md"
  index_row "$1" "$2" >> "$repo/specs/README.md"
  g add -A > /dev/null
  g commit -q -m "add $1"
}

# pr_record N STATE BASE HEAD MERGED_AT SHA: the fake GitHub's pull request.
pr_record() {
  mkdir -p "$FAKE_STATE/pr"
  printf '%s\t%s\t%s\t%s\t%s\n' "$2" "$3" "$4" "$5" "$6" > "$FAKE_STATE/pr/$1"
}

# merge_pr N DATE: merges develop into main as pull request N, pushes both and records it.
merge_pr() {
  g checkout -q main
  g merge -q --no-ff develop -m "Merge pull request #$1 from owner/develop"
  local sha
  sha="$(g rev-parse HEAD)"
  g push -q origin main develop 2> /dev/null
  g checkout -q develop
  pr_record "$1" MERGED main develop "$2" "$sha"
  echo "$sha"
}

# new_repo NAME: a repository with merge #1 (before the release script existed) and merge #2
# (the release script and feature 002); sets repo, FAKE_STATE, FAKE_ORIGIN, sha1, sha2.
new_repo() {
  repo="$tmp_root/$1"
  export FAKE_STATE="$tmp_root/$1-state"
  export FAKE_ORIGIN="$tmp_root/$1-origin.git"
  mkdir -p "$repo" "$FAKE_STATE"
  git init -q --bare -b develop "$FAKE_ORIGIN"
  git init -q -b develop "$repo"
  g remote add origin "$FAKE_ORIGIN"
  mkdir -p "$repo/specs"
  printf '# Specifications\n\n| Feature | Content | Status |\n| --- | --- | --- |\n' > "$repo/specs/README.md"
  printf '.dev/\n' > "$repo/.gitignore"
  echo one > "$repo/build_marker"
  g add -A > /dev/null
  g commit -q -m initial
  g branch main
  g push -q origin develop main 2> /dev/null
  add_spec 001-first 'The first feature'
  sha1="$(merge_pr 1 2026-12-01T10:00:00Z)"
  mkdir -p "$repo/scripts" "$repo/tool"
  cp "$root/scripts/release.sh" "$root/scripts/_env.sh" "$repo/scripts/"
  cp "$root/tool/release_plan.dart" "$repo/tool/"
  g add -A > /dev/null
  g commit -q -m 'add the release script'
  add_spec 002-second 'The second feature'
  sha2="$(merge_pr 2 2026-12-05T10:00:00Z)"
}

export FIN_CHART_GH="$bin/gh" FIN_CHART_FLUTTER="$bin/flutter" FIN_CHART_AAPT2="$bin/aapt2" \
  FIN_CHART_APKSIGNER="$bin/apksigner"

# run_release ARGS...: runs the repository's release script with standard input closed; leaves its
# output in $out and its exit code in $status.
run_release() {
  out="$(cd "$repo" && bash scripts/release.sh "$@" 2>&1 < /dev/null)"
  status=$?
}

# --- R2: usage and tools -----------------------------------------------------------------------

new_repo usage
run_release
expect "1 no subcommand is a usage error (exit 2)" test "$status" -eq 2
run_release propose
expect "2 propose without a pull request is a usage error" test "$status" -eq 2
run_release propose 12x
expect "3 a pull request that is not a number is a usage error" test "$status" -eq 2
run_release publish 2 --version
expect "4 --version without a value is a usage error" test "$status" -eq 2
run_release decline 2 --version 0.3.0
expect "5 decline takes no version" test "$status" -eq 2
run_release pending extra
expect "6 pending takes no argument" test "$status" -eq 2
run_release release 2
expect "7 an unknown subcommand is a usage error" test "$status" -eq 2

FIN_CHART_GH="$tmp_root/no-such-gh" run_release pending
expect "8 a missing gh exits 7" test "$status" -eq 7
expect "9 the missing tool is named" contains "$out" "no-such-gh"
FIN_CHART_APKSIGNER="$tmp_root/no-such-apksigner" run_release publish 2
expect "10 publish without apksigner exits 7" test "$status" -eq 7
FIN_CHART_APKSIGNER="$tmp_root/no-such-apksigner" run_release propose 2
expect "11 propose needs no build tool" test "$status" -ne 7
FIN_CHART_FLUTTER="$tmp_root/no-such-flutter" run_release publish 2
expect "12 publish without flutter exits 7" test "$status" -eq 7

tag_in() { git -C "$1" rev-parse -q --verify "refs/tags/$2" 2> /dev/null; }
gh_calls() { cat "$FAKE_STATE/calls" 2> /dev/null; }
comments() { cat "$FAKE_STATE/comments/$1" 2> /dev/null; }

# --- R1, R2: propose (US1, SC-003) -------------------------------------------------------------

new_repo propose
run_release propose 2
expect "13 propose of the first release exits 0" test "$status" -eq 0
expect "14 propose shows the version" contains "$out" "version: 0.2.0"
expect "15 propose shows the build" contains "$out" "build: 2"
expect "16 propose shows the kind" contains "$out" "kind: feature"
expect "17 propose shows the asset name" contains "$out" "asset: fin_chart-v0.2.0-debug-signed.apk"
expect "18 the first release lists every feature of the tree" \
  bash -c 'grep -qF "001-first" <<< "$1" && grep -qF "002-second" <<< "$1"' _ "$out"
expect "19 propose shows the notes with their links at the tag" \
  contains "$out" "https://github.com/owner/fin_chart/blob/v0.2.0/specs/002-second/spec.md"
expect "20 propose writes the proposal under .dev/release/<tag>/" test -f "$repo/.dev/release/v0.2.0/notes.md"
expect "21 propose comments nothing" test ! -e "$FAKE_STATE/comments/2"
expect "22 propose creates no release" test ! -e "$FAKE_STATE/release"
expect "23 propose makes no writing gh call" bash -c '! grep -qE "^gh (pr comment|release (create|edit|delete)|api)" <<< "$1"' _ "$(gh_calls)"
expect "24 propose builds nothing" test ! -e "$FAKE_STATE/flutter-calls"
pr_record 3 MERGED develop 003-x 2026-12-06T10:00:00Z "$sha2"
run_release propose 3
expect "25 a pull request into develop is refused" bash -c '[ "$1" -eq 4 ] && grep -qF "refused: notRelease" <<< "$2"' _ "$status" "$out"
pr_record 4 MERGED main hotfix 2026-12-06T10:00:00Z "$sha2"
run_release propose 4
expect "26 a pull request from another branch into main is refused" test "$status" -eq 4
pr_record 5 OPEN main develop - -
run_release propose 5
expect "27 a pull request not merged is refused" bash -c '[ "$1" -eq 4 ] && grep -qF "refused: notRelease" <<< "$2"' _ "$status" "$out"
run_release propose 1
expect "28 a merge from before the release script is refused" bash -c '[ "$1" -eq 4 ] && grep -qF "refused: notRelease" <<< "$2"' _ "$status" "$out"
run_release propose 2 --version 0.1.0
expect "29 propose refuses a version that is not greater" bash -c '[ "$1" -eq 4 ] && grep -qF "refused: notGreater" <<< "$2"' _ "$status" "$out"

# --- R2, R2.5: decline and pending (US1, FR-001, FR-002) ----------------------------------------

new_repo decline
run_release pending
expect "30 pending exits 0" test "$status" -eq 0
expect "31 pending lists the undecided merge" contains "$out" "pending: #2 merged 2026-12-05T10:00:00Z $sha2"
expect "32 merges from before the release script are never pending" lacks "$out" "#1 "
add_spec 003-fix 'Bug fix: the third change'
sha3="$(merge_pr 3 2026-12-07T10:00:00Z)"
run_release pending
expect "33 pending lists the newest first" test "$(grep -o '#[0-9]*' <<< "$out" | tr '\n' ' ')" = "#3 #2 "
# GitHub may list an older merge without the release script last (found on the real repository).
pr_record 9 MERGED main develop 2026-11-20T10:00:00Z "$sha1"
run_release pending
expect "33a an old merge listed last does not break pending" \
  bash -c '[ "$1" -eq 0 ] && [ "$(grep -o "#[0-9]*" <<< "$2" | tr "\n" " ")" = "#3 #2 " ]' _ "$status" "$out"
rm -f "$FAKE_STATE/pr/9"
run_release publish 2
expect "34 an older pending merge cannot be published" bash -c '[ "$1" -eq 4 ] && grep -qF "refused: notNewest" <<< "$2"' _ "$status" "$out"
expect "35 the refused publish builds nothing" test ! -e "$FAKE_STATE/flutter-calls"
run_release decline 2
expect "36 an older pending merge may be declined" test "$status" -eq 0
expect "37 decline records the decision comment" \
  bash -c 'grep -qxF "<!-- fin_chart-release-decision -->" <<< "$1" && grep -qxF "Release decision: no" <<< "$1"' _ "$(comments 2)"
run_release decline 2
expect "38 a second decision is refused as decided" bash -c '[ "$1" -eq 4 ] && grep -qF "refused: decided" <<< "$2"' _ "$status" "$out"
run_release pending
expect "39 a declined merge is no longer pending" bash -c '! grep -qF "#2 " <<< "$1" && grep -qF "#3 " <<< "$1"' _ "$out"
run_release decline 1
expect "40 a merge from before the release script cannot be declined" test "$status" -eq 4
expect "41 no release, tag or build after declines" \
  bash -c '[ ! -e "$1/release" ] && [ -z "$(git -C "$2" tag)" ] && [ ! -e "$1/flutter-calls" ]' _ "$FAKE_STATE" "$FAKE_ORIGIN"
touch "$FAKE_STATE/offline"
run_release pending
expect "42 pending exits 3 when GitHub cannot be reached" test "$status" -eq 3
run_release decline 3
expect "43 decline exits 3 when GitHub cannot be reached" test "$status" -eq 3
rm -f "$FAKE_STATE/offline"

# --- R2.1-R2.4: publish (US1, FR-003, SC-003) ---------------------------------------------------

new_repo publish
echo two > "$repo/build_marker" # a working tree change the build must not see (R2.2)
run_release publish 2
expect "44 publish exits 0 with standard input closed" test "$status" -eq 0
rel="$FAKE_STATE/release/v0.2.0"
expect "45 the release is published, not a draft" test "$(cat "$rel/draft" 2> /dev/null)" = false
expect "46 the release targets the merge commit" test "$(cat "$rel/target" 2> /dev/null)" = "$sha2"
expect "47 the release title" test "$(cat "$rel/title" 2> /dev/null)" = "fin_chart v0.2.0"
expect "48 the tag is created at the merge commit on GitHub" test "$(tag_in "$FAKE_ORIGIN" v0.2.0)" = "$sha2"
expect "49 the tag is fetched locally" test "$(tag_in "$repo" v0.2.0)" = "$sha2"
expect "50 the decision comment names the version, build and release" \
  bash -c 'grep -qxF "<!-- fin_chart-release-decision -->" <<< "$1" && grep -qxF "Release decision: v0.2.0 (build 2) https://github.com/owner/fin_chart/releases/tag/v0.2.0" <<< "$1"' _ "$(comments 2)"
flutter_call="$(cat "$FAKE_STATE/flutter-calls" 2> /dev/null)"
expect "51 the APK is built once" test "$(grep -c . <<< "$flutter_call")" -eq 1
expect "52 the APK is a release build with the version" \
  contains "$flutter_call" "build apk --release --build-name 0.2.0 --build-number 2 --dart-define=FIN_CHART_VERSION=0.2.0+2"
expect "53 the APK is built from the merge commit, not the working tree" \
  bash -c 'grep -qF "commit=$2 " <<< "$1" && grep -qF "marker=one" <<< "$1"' _ "$flutter_call" "$sha2"
expect "54 the APK is kept under .dev/release/<tag>/" test -f "$repo/.dev/release/v0.2.0/fin_chart-v0.2.0-debug-signed.apk"
expect "55 the build worktree is removed" test "$(g worktree list | grep -c .)" -eq 1
expect "56 publish never pushes, changes protection or skips hooks" \
  bash -c '! grep -nE "git[^|]* push|--no-verify|branches/.*/protection" "$1" && ! grep -qE "^gh api" <<< "$2"' _ "$root/scripts/release.sh" "$(gh_calls)"
run_release pending
expect "57 a published merge is no longer pending" test -z "$out"
run_release publish 2
expect "58 a second publish is refused as decided" bash -c '[ "$1" -eq 4 ] && grep -qF "refused: decided" <<< "$2"' _ "$status" "$out"
add_spec 003-fix 'Bug fix: the third change'
merge_pr 3 2026-12-07T10:00:00Z > /dev/null
run_release propose 3
expect "59 the next proposal follows the previous release" \
  bash -c 'grep -qF "version: 0.2.1" <<< "$1" && grep -qF "build: 3" <<< "$1" && grep -qF "previous: 0.2.0" <<< "$1"' _ "$out"
expect "60 the next proposal lists only the new specification" \
  bash -c 'grep -qF "003-fix" <<< "$1" && ! grep -qF "002-second" <<< "$1"' _ "$out"

# --- R2.3: failures leave nothing half published (FR-010) ---------------------------------------

new_repo failures
# nothing_left: no release, draft or tag on the fake GitHub, no worktree left.
nothing_left() {
  [ ! -e "$FAKE_STATE/release/v0.2.0" ] && [ -z "$(tag_in "$FAKE_ORIGIN" v0.2.0)" ] &&
    [ "$(g worktree list | grep -c .)" -eq 1 ] && [ ! -e "$FAKE_STATE/comments/2" ]
}
for point in flutter upload release-view release-edit; do
  # flutter: the build; upload: the asset of a created draft; release-view: the draft check;
  # release-edit: the publication of the draft.
  mkdir -p "$FAKE_STATE/fail"
  touch "$FAKE_STATE/fail/$point"
  run_release publish 2
  expect "61 a failure at $point exits 5" test "$status" -eq 5
  expect "62 a failure at $point leaves no release, draft or tag" nothing_left
  expect "63 a failure at $point says nothing was published" contains "$out" "nothing was published"
  rm -rf "$FAKE_STATE/fail"
done
mkdir -p "$FAKE_STATE/fail" && touch "$FAKE_STATE/fail/pr-comment"
run_release publish 2
expect "64 a failure after publishing exits 5" test "$status" -eq 5
expect "65 a failure after publishing names the published release" \
  contains "$out" "https://github.com/owner/fin_chart/releases/tag/v0.2.0"
expect "66 the release stays published" test "$(cat "$FAKE_STATE/release/v0.2.0/draft" 2> /dev/null)" = false
rm -rf "$FAKE_STATE/fail"

# --- US3: the agreed contents (FR-008, FR-009, SC-004) ------------------------------------------

new_repo contents
add_spec 003-fix 'Bug fix: the third change'
add_spec 004-fourth 'The fourth feature, with `code` and a | bar'
sha_c="$(merge_pr 3 2026-12-07T10:00:00Z)"
echo changed > "$repo/build_marker"
run_release propose 3
proposed="$repo/.dev/release/v0.2.0/notes.md"
cp "$proposed" "$tmp_root/contents-proposed.md"
run_release publish 3
rel="$FAKE_STATE/release/v0.2.0"
expect "99 the published notes are the proposed notes, unchanged" cmp -s "$tmp_root/contents-proposed.md" "$rel/body"
body="$(cat "$rel/body" 2> /dev/null)"
expect "100 every feature of the tree appears once in the first release" \
  bash -c 'for f in 001-first 002-second 003-fix 004-fourth; do [ "$(grep -c "^- \[$f\]" <<< "$1")" -eq 1 ] || exit 1; done' _ "$body"
expect "101 every entry links to its specification at the tag" \
  bash -c '[ "$(grep -c "(https://github.com/owner/fin_chart/blob/v0.2.0/specs/[0-9]\{3\}-[a-z-]*/spec.md)" <<< "$1")" -eq 4 ]' _ "$body"
expect "102 entries keep the index content" contains "$body" 'The fourth feature, with `code` and a | bar'
expect "103 fixes are listed under Bug fixes" \
  bash -c 'sed -n "/^## Bug fixes/,/^## Android APK/p" <<< "$1" | grep -qF "003-fix"' _ "$body"
expect "104 the notes carry the debug-signed APK notice" contains "$body" "signed with the Android debug key"
expect "105 the release carries exactly the APK, no other build file" \
  test "$(ls "$rel/assets" 2> /dev/null | tr '\n' ' ')" = "fin_chart-v0.2.0-debug-signed.apk "
expect "106 the uploaded APK is the one built from the merge commit" \
  bash -c 'grep -qx "versionName=0.2.0" "$1" && grep -qF "commit=$2 " "$3"' _ "$rel/assets/fin_chart-v0.2.0-debug-signed.apk" "$sha_c" "$FAKE_STATE/flutter-calls"

# --- US2: the owner's version (FR-006, data-model "Validation") ---------------------------------

new_repo version
run_release publish 2 --version 0.1.0
expect "74 publish refuses a version not greater than the previous" \
  bash -c '[ "$1" -eq 4 ] && grep -qF "refused: notGreater" <<< "$2"' _ "$status" "$out"
run_release publish 2 --version 0.3
expect "75 publish refuses a version not in the form" \
  bash -c '[ "$1" -eq 4 ] && grep -qF "refused: form" <<< "$2"' _ "$status" "$out"
# side_commit NAME: a commit on a side branch pushed to origin, outside main's history (a tag on it
# is not a previous release of any merge).
side_commit() {
  g checkout -q -b "$1" develop
  echo "$1" > "$repo/$1.txt"
  g add -A > /dev/null
  g commit -q -m "$1"
  g push -q origin "$1" 2> /dev/null
  g checkout -q develop
  g rev-parse "$1"
}
git -C "$FAKE_ORIGIN" tag v0.3.0 "$(side_commit side-a)"
run_release publish 2 --version 0.3.0
expect "76 publish refuses a version tagged on GitHub only" \
  bash -c '[ "$1" -eq 4 ] && grep -qF "refused: tagged: v0.3.0" <<< "$2"' _ "$status" "$out"
g tag v0.4.0 "$(side_commit side-b)"
run_release propose 2 --version 0.4.0
expect "77 propose refuses a version tagged locally" \
  bash -c '[ "$1" -eq 4 ] && grep -qF "refused: tagged: v0.4.0" <<< "$2"' _ "$status" "$out"
expect "78 refused versions build nothing and publish nothing" \
  bash -c '[ ! -e "$1/flutter-calls" ] && [ ! -e "$1/release" ] && [ ! -e "$1/comments/2" ]' _ "$FAKE_STATE"
run_release propose 2 --version 0.5.0
expect "79 propose accepts a greater, untagged version" \
  bash -c '[ "$1" -eq 0 ] && grep -qF "version: 0.5.0" <<< "$2" && grep -qF "build: 2" <<< "$2"' _ "$status" "$out"

# --- US2: the APK checks (research D6, SC-004) ---------------------------------------------------

new_repo apk
for case in "apk-version-name:0.1.0:apkVersion" "apk-version-code:7:apkVersion" \
  "apk-signer:C=US, O=Someone, CN=Release:apkSigner"; do
  IFS=: read -r file value reason <<< "$case"
  echo "$value" > "$FAKE_STATE/$file"
  run_release publish 2
  expect "80 an APK with a wrong $file is refused ($reason)" \
    bash -c '[ "$1" -eq 4 ] && grep -qF "refused: $3" <<< "$2"' _ "$status" "$out" "$reason"
  expect "81 a wrong $file creates no draft, release, tag or comment" \
    bash -c '[ ! -e "$1/release" ] && [ -z "$(git -C "$2" tag)" ] && [ ! -e "$1/comments/2" ]' _ "$FAKE_STATE" "$FAKE_ORIGIN"
  rm -f "$FAKE_STATE/$file"
done
printf 'Signer #1 certificate DN: C=US, O=Android, CN=Android Debug\nSigner #2 certificate DN: CN=Other' > "$FAKE_STATE/apk-signer"
run_release publish 2
expect "82 an APK with a second signer is refused" bash -c '[ "$1" -eq 4 ] && grep -qF "refused: apkSigner" <<< "$2"' _ "$status" "$out"
rm -f "$FAKE_STATE/apk-signer"

# --- US2: the read-only release check (research D8, SC-002) --------------------------------------

# make_release TAG SHA BUILD: a published release as publish leaves it, with its tag on GitHub.
make_release() {
  local d="$FAKE_STATE/release/$1"
  mkdir -p "$d/assets"
  echo false > "$d/draft"
  echo false > "$d/prerelease"
  echo "$2" > "$d/target"
  echo "fin_chart $1" > "$d/title"
  printf 'Version %s (build %s).\n\n`fin_chart-%s-debug-signed.apk` is signed with the Android debug key: it is for trying the app only.\n\n<!-- fin_chart-release build=%s -->\n' \
    "${1#v}" "$3" "$1" "$3" > "$d/body"
  echo apk > "$d/assets/fin_chart-$1-debug-signed.apk"
  git -C "$FAKE_ORIGIN" tag "$1" "$2"
}

# check_repo NAME: two consistent releases, v0.2.0 at merge #2 and v0.3.0 at merge #3.
check_repo() {
  new_repo "$1"
  add_spec 003-third 'The third feature'
  sha3="$(merge_pr 3 2026-12-07T10:00:00Z)"
  make_release v0.2.0 "$sha2" 2
  make_release v0.3.0 "$sha3" 3
}

new_repo check-empty
run_release check
expect "83 no release is consistent" bash -c '[ "$1" -eq 0 ] && grep -qxF "github-releases: ok (0 releases)" <<< "$2"' _ "$status" "$out"
check_repo check-ok
run_release check
expect "84 consistent releases pass" bash -c '[ "$1" -eq 0 ] && grep -qxF "github-releases: ok (2 releases)" <<< "$2"' _ "$status" "$out"
expect "85 the check changes nothing on GitHub" \
  bash -c '! grep -qE "^gh (pr comment|release (create|edit|delete)|api)" <<< "$1"' _ "$(gh_calls)"

# check_case NUMBER NAME WORDS MUTATION: a fresh pair of releases, the mutation (a shell command
# run with FAKE_STATE, FAKE_ORIGIN, repo, sha2 and sha3 set), then check must exit 1 naming WORDS.
check_case() {
  check_repo "check-$1"
  local rel="$FAKE_STATE/release"
  eval "$4"
  run_release check
  expect "$1 the check fails on $2" bash -c '[ "$1" -eq 1 ] && grep -qF -- "$3" <<< "$2"' _ "$status" "$out" "$3"
}
check_case 86 "a draft" "v0.3.0: is a draft" 'echo true > "$rel/v0.3.0/draft"'
check_case 87 "a pre-release" "v0.3.0: is a pre-release" 'echo true > "$rel/v0.3.0/prerelease"'
check_case 88 "a tag not in the version form" "release-1: tag not in the form" \
  'make_release release-1 "$sha3" 4'
check_case 89 "a tag off main's first-parent history" "v0.4.0: tag is not on the first-parent history of main" \
  'make_release v0.4.0 "$(g rev-parse develop)" 4'
check_case 90 "a version not growing" "v0.1.5: version does not grow" \
  'add_spec 004-four "Four"; sha4="$(merge_pr 4 2026-12-08T10:00:00Z)"; make_release v0.1.5 "$sha4" 4'
check_case 91 "a build not growing" "v0.3.0: build 2 does not grow" \
  'sed -i "s/build=3/build=2/" "$rel/v0.3.0/body"'
check_case 92 "a missing build line" "v0.3.0: no build line" \
  'sed -i "/fin_chart-release build/d" "$rel/v0.3.0/body"'
check_case 93 "a missing asset" "v0.3.0: assets" 'rm -f "$rel/v0.3.0/assets/"*'
check_case 94 "an extra asset" "v0.3.0: assets" 'echo x > "$rel/v0.3.0/assets/extra.txt"'
check_case 95 "a misnamed asset" "v0.3.0: assets" \
  'mv "$rel/v0.3.0/assets/fin_chart-v0.3.0-debug-signed.apk" "$rel/v0.3.0/assets/app-release.apk"'
check_case 96 "notes without the APK notice" "v0.3.0: notes lack the debug-signed APK notice" \
  'sed -i "s/signed with the Android debug key/signed/" "$rel/v0.3.0/body"'
check_case 97 "a release without its tag" "v0.3.0: tag missing" \
  'git -C "$FAKE_ORIGIN" tag -d v0.3.0 > /dev/null'
check_repo check-offline
touch "$FAKE_STATE/offline"
run_release check
expect "98 the check exits 3 when GitHub cannot be reached" test "$status" -eq 3

# --- R3: the SessionStart reminder (FR-001) -----------------------------------------------------

hook_dir="$tmp_root/hook"
mkdir -p "$hook_dir/scripts"
echo 'echo "SESSION SHOWN"' > "$hook_dir/scripts/session_show.sh"
# fake_pending EXIT [SLEEP]: the release script of the hook's project.
fake_pending() {
  printf '#!/usr/bin/env bash\nsleep %s\n[ "$1" = pending ] || exit 2\n%s\nexit %s\n' "${2:-0}" \
    'echo "pending: #7 merged 2026-12-10T08:00:00Z abc123"; echo "pending: #5 merged 2026-12-03T08:00:00Z def456"' \
    "$1" > "$hook_dir/scripts/release.sh"
}
run_hook() {
  out="$(CLAUDE_PROJECT_DIR="$hook_dir" FIN_CHART_RELEASE_PENDING_TIMEOUT=1 \
    bash "$root/dev_config/claude/hooks/session_start.sh" 2>&1 < /dev/null)"
  status=$?
}
fake_pending 0
run_hook
expect "67 the reminder names every pending merge" \
  bash -c 'grep -qxF "Release decision pending for #7 (merged 2026-12-10T08:00:00Z): ask the owner (CLAUDE.md \"Releases\")." <<< "$1" && grep -qF "for #5 " <<< "$1"' _ "$out"
expect "68 the previous session is still shown" contains "$out" "SESSION SHOWN"
expect "69 the hook exits 0" test "$status" -eq 0
printf '#!/usr/bin/env bash\nexit 0\n' > "$hook_dir/scripts/release.sh"
run_hook
expect "70 no reminder without pending merges" lacks "$out" "Release decision pending"
fake_pending 3
run_hook
expect "71 no reminder when GitHub cannot be reached" lacks "$out" "Release decision pending"
fake_pending 0 5
start=$SECONDS
run_hook
expect "72 a slow GitHub is cut off by the time limit" \
  bash -c '[ "$1" -lt 4 ] && ! grep -qF "Release decision pending" <<< "$2"' _ "$((SECONDS - start))" "$out"
rm -f "$hook_dir/scripts/release.sh"
run_hook
expect "73 a project without the release script gets no reminder" \
  bash -c '[ "$1" -eq 0 ] && ! grep -qF "Release decision" <<< "$2"' _ "$status" "$out"

echo
echo "[test_release] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
