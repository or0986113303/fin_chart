#!/usr/bin/env bash
# The flutter-version check item (020 research D3): the Flutter in use must be the version
# pinned in dev_config/flutter-version, which the GitHub workflow installs, so a local
# upgrade without updating the pin (or the reverse) is noticed.
#
# Usage: scripts/check_flutter_version.sh
# Environment: FIN_CHART_FLUTTER (the flutter command [flutter]),
#              FIN_CHART_FLUTTER_PIN (the pin file [dev_config/flutter-version]); tests only.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

flutter_bin="${FIN_CHART_FLUTTER:-flutter}"
pin_file="${FIN_CHART_FLUTTER_PIN:-dev_config/flutter-version}"

pinned="$(tr -d '[:space:]' < "$pin_file" 2> /dev/null)"
if [ -z "$pinned" ]; then
  echo "[flutter-version] $pin_file is missing or empty"
  exit 1
fi
actual="$("$flutter_bin" --version --machine 2> /dev/null |
  sed -nE 's/.*"frameworkVersion"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' | head -n 1)"
if [ -z "$actual" ]; then
  echo "[flutter-version] could not read the version from '$flutter_bin --version --machine'"
  exit 1
fi
if [ "$actual" != "$pinned" ]; then
  echo "[flutter-version] Flutter $actual is in use, but $pin_file pins $pinned."
  echo "Use Flutter $pinned, or update $pin_file in the same change as the upgrade."
  exit 1
fi
echo "[flutter-version] Flutter $actual, as pinned in $pin_file"
