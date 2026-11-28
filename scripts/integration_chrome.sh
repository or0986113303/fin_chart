#!/usr/bin/env bash
# Chrome for the web integration run (014 research.md D6). `flutter drive` starts Chrome with a
# hard-coded --disable-notifications, which removes window.Notification, so the notification
# wrapper could never be tested in the browser. scripts/integration_test.sh passes this file as
# `flutter drive --chrome-binary`; chromedriver runs it in place of Chrome, and it drops that one
# flag and runs the real Chrome with every other argument unchanged.
#
# Chrome: FIN_CHART_CHROME, else google-chrome on PATH.
set -u
chrome="${FIN_CHART_CHROME:-google-chrome}"
args=()
for arg in "$@"; do
  if [ "$arg" != --disable-notifications ]; then
    args+=("$arg")
  fi
done
exec "$chrome" ${args[@]+"${args[@]}"}
