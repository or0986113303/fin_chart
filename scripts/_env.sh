#!/usr/bin/env bash
# 共用環境設定：由其他腳本以 source 載入。
# 確保即使 VS Code / hook 沒有載入 ~/.bashrc，也找得到 WSL 內的 Flutter 與 Android SDK。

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

# 將記錄檔中的 ANSI 色碼移除，方便後續分析。
strip_ansi() {
  sed -E 's/\x1B\[[0-9;]*[A-Za-z]//g'
}
