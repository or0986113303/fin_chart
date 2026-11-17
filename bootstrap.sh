#!/usr/bin/env bash
# fin_chart 開發環境一鍵安裝（在 WSL 內執行一次）
#
#   bash /mnt/e/SW/Code/flutter/fin_chart/bootstrap.sh
#
# 會做的事：
#   1. 以 apt 安裝必要套件（git、curl、unzip、JDK 17 …，需要 sudo 密碼）
#   2. 安裝 Flutter SDK（stable）到 ~/development/flutter
#   3. 安裝 Android 指令列工具到 ~/Android/Sdk 並接受授權
#   4. 把專案複製到 WSL 檔案系統 ~/projects/fin_chart，產生 android/、web/ 平台檔
#   5. flutter pub get，執行一次解析器 + 測試
#   6. 安裝 VS Code 擴充套件（WSL 端）並開啟專案
#
# 不會自動安裝 .vscode/ 與 .claude/ 設定（含自動執行的 hooks 與工作）；
# 請在安裝完成後自行執行 scripts/install_dev_config.sh。
#
# 可重複執行：已完成的步驟會略過；已複製過的專案不會被覆蓋（加 --force-copy 才會覆蓋）。
# 可用環境變數調整：FIN_CHART_DEST（專案位置）、SKIP_ANDROID=1（不裝 Android SDK）。
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${FIN_CHART_DEST:-$HOME/projects/fin_chart}"
FLUTTER_DIR="$HOME/development/flutter"
ANDROID_SDK="$HOME/Android/Sdk"
CMDLINE_TOOLS_URL="https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
FORCE_COPY=0
[ "${1:-}" = "--force-copy" ] && FORCE_COPY=1

step() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[注意] %s\033[0m\n' "$*"; }

if [ -z "${WSL_DISTRO_NAME:-}" ]; then
  warn "看起來不是在 WSL 內執行；腳本仍會繼續，但只在 Ubuntu / Debian 上測試設計。"
fi
if ! command -v apt-get >/dev/null 2>&1; then
  echo "找不到 apt-get。此腳本支援 Ubuntu / Debian 系列的 WSL 發行版。" >&2
  exit 1
fi

# ---------------------------------------------------------------- 1. 系統套件
step "1/6 安裝系統套件（需要 sudo）"
sudo apt-get update
sudo apt-get install -y \
  curl git unzip xz-utils zip rsync python3 ca-certificates \
  libglu1-mesa openjdk-17-jdk

# ---------------------------------------------------------------- 2. Flutter
step "2/6 安裝 Flutter SDK（stable）"
if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  mkdir -p "$(dirname "$FLUTTER_DIR")"
  git clone -b stable --single-branch https://github.com/flutter/flutter.git "$FLUTTER_DIR"
else
  echo "已存在：$FLUTTER_DIR"
fi
export PATH="$FLUTTER_DIR/bin:$PATH"

# 寫入 ~/.bashrc（只寫一次）。放在 PATH 最前面，避免誤用 Windows 端的 Flutter。
if ! grep -q '# >>> fin_chart dev env >>>' "$HOME/.bashrc" 2>/dev/null; then
  cat >> "$HOME/.bashrc" <<'EOF'

# >>> fin_chart dev env >>>
export PATH="$HOME/development/flutter/bin:$PATH"
export ANDROID_HOME="$HOME/Android/Sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
# <<< fin_chart dev env <<<
EOF
  echo "已將 Flutter / Android SDK 路徑加入 ~/.bashrc"
fi

flutter config --no-analytics >/dev/null 2>&1 || true
flutter --version

# ---------------------------------------------------------------- 3. Android
if [ "${SKIP_ANDROID:-0}" = "1" ]; then
  step "3/6 略過 Android SDK（SKIP_ANDROID=1）"
else
  step "3/6 安裝 Android 指令列工具"
  export ANDROID_HOME="$ANDROID_SDK"
  export ANDROID_SDK_ROOT="$ANDROID_SDK"
  if [ ! -x "$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" ]; then
    tmp="$(mktemp -d)"
    curl -fL "$CMDLINE_TOOLS_URL" -o "$tmp/cmdline-tools.zip"
    unzip -q "$tmp/cmdline-tools.zip" -d "$tmp"
    mkdir -p "$ANDROID_SDK/cmdline-tools"
    rm -rf "$ANDROID_SDK/cmdline-tools/latest"
    mv "$tmp/cmdline-tools" "$ANDROID_SDK/cmdline-tools/latest"
    rm -rf "$tmp"
  else
    echo "已存在：$ANDROID_SDK/cmdline-tools/latest"
  fi
  export PATH="$ANDROID_SDK/cmdline-tools/latest/bin:$ANDROID_SDK/platform-tools:$PATH"

  # `yes` 在對方結束時會收到 SIGPIPE，這裡暫時關閉 pipefail。
  set +o pipefail
  yes | sdkmanager --licenses >/dev/null
  yes | sdkmanager "platform-tools"
  set -o pipefail

  flutter config --android-sdk "$ANDROID_SDK" >/dev/null
  set +o pipefail
  yes | flutter doctor --android-licenses >/dev/null 2>&1 || true
  set -o pipefail
  echo "其餘的 Android platform / build-tools 會在第一次建置 APK 時由 Gradle 自動下載。"
fi

flutter config --enable-web >/dev/null 2>&1 || true

# ---------------------------------------------------------------- 4. 專案
step "4/6 建立專案：$DEST"
mkdir -p "$DEST"
if [ ! -d "$DEST/android" ] || [ ! -d "$DEST/web" ]; then
  flutter create --platforms=android,web --project-name fin_chart --org com.example "$DEST"
fi

if [ ! -f "$DEST/.kit-installed" ] || [ "$FORCE_COPY" = "1" ]; then
  if [ "$SRC" != "$DEST" ]; then
    rsync -a \
      --exclude 'bootstrap.sh' --exclude '.dev/' --exclude 'build/' \
      --exclude '.dart_tool/' --exclude '.kit-installed' \
      "$SRC"/ "$DEST"/
  fi
  # flutter create 產生的範例測試參照不存在的 MyApp，移除。
  if [ -f "$DEST/test/widget_test.dart" ] && grep -q 'MyApp' "$DEST/test/widget_test.dart"; then
    rm -f "$DEST/test/widget_test.dart"
  fi
  date '+%Y-%m-%d %H:%M:%S' > "$DEST/.kit-installed"
  echo "已複製專案檔到 $DEST"
else
  echo "專案檔先前已複製，保留 WSL 端現有內容（要覆蓋請加 --force-copy）。"
fi
chmod +x "$DEST"/scripts/*.sh 2>/dev/null || true

# 正式版 APK 需要網路權限（flutter create 只在 debug / profile 加入）。
manifest="$DEST/android/app/src/main/AndroidManifest.xml"
if [ -f "$manifest" ] && ! grep -q 'android.permission.INTERNET' "$manifest"; then
  sed -i '0,/<application/s//<uses-permission android:name="android.permission.INTERNET"\/>\n    <application/' "$manifest"
  echo "已在 AndroidManifest.xml 加入 INTERNET 權限"
fi

cd "$DEST"
if [ ! -d .git ]; then
  git init -q
  echo "已初始化 git（尚未提交）"
fi

# ---------------------------------------------------------------- 5. 相依套件與檢查
step "5/6 flutter pub get 與第一次檢查"
flutter pub get
if bash scripts/check.sh; then
  echo "第一次檢查通過。"
else
  warn "第一次檢查有問題，這是預期中可能發生的情況（程式尚未在真實 Flutter 環境跑過）。"
  warn "記錄在 $DEST/.dev/logs/，在 VS Code 開啟 Claude Code 後請它依記錄修正即可。"
fi

# ---------------------------------------------------------------- 6. VS Code
step "6/6 VS Code"
if command -v code >/dev/null 2>&1; then
  for ext in Dart-Code.dart-code Dart-Code.flutter anthropic.claude-code; do
    code --install-extension "$ext" --force >/dev/null 2>&1 \
      && echo "已安裝擴充套件：$ext" \
      || warn "擴充套件 $ext 安裝失敗，可稍後在 VS Code 內手動安裝。"
  done
  code "$DEST" || true
else
  warn "找不到 code 指令。請在 Windows 的 VS Code 按 F1 →「WSL: Open Folder in WSL」→ 選 $DEST"
fi

step "完成"
flutter doctor || true
cat <<EOF

專案位置（WSL）：$DEST
接下來：
  1. 重新開啟終端機（或執行 source ~/.bashrc）讓 PATH 生效。
  2. 安裝 VS Code 工作與 Claude Code hooks（含自動執行的項目，請先看過 dev_config/）：
       cd $DEST && bash scripts/install_dev_config.sh
  3. VS Code 重新載入後，第一次開啟時允許「自動執行工作」，
     之後每次開啟都會顯示上次的工作紀錄。
  4. 在 VS Code 開啟 Claude Code，它會自動讀取上次紀錄並依 CLAUDE.md 的流程工作。
  5. 說明文件：$DEST/README.md
EOF
