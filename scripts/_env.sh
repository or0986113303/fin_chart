#!/usr/bin/env bash
# Shared environment, sourced by the other scripts.
# Makes the WSL Flutter and Android SDKs available even when VS Code or a hook
# did not load ~/.bashrc.

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export PROJECT_DIR

if [ -d "$HOME/development/flutter/bin" ]; then
  export PATH="$HOME/development/flutter/bin:$PATH"
fi
if [ -d "$HOME/Android/Sdk" ]; then
  export ANDROID_HOME="$HOME/Android/Sdk"
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
  export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
fi

LOG_DIR="$PROJECT_DIR/.dev/logs"
SESSION_DIR="$PROJECT_DIR/.dev/session"
export LOG_DIR SESSION_DIR
mkdir -p "$LOG_DIR" "$SESSION_DIR"

# Remove ANSI color codes so the logs are easy to read and search.
strip_ansi() {
  sed -E 's/\x1B\[[0-9;]*[A-Za-z]//g'
}
