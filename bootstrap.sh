#!/usr/bin/env bash
# One-time setup of the fin_chart development environment (run once inside WSL)
#
#   bash /mnt/e/SW/Code/flutter/fin_chart/bootstrap.sh
#
# What it does:
#   1. Installs required apt packages (git, curl, unzip, JDK 17, ...; asks for the sudo password)
#   2. Installs the Flutter SDK (stable) into ~/development/flutter
#   3. Installs the Android command-line tools into ~/Android/Sdk and accepts the licenses
#   4. Installs uv and the Spec Kit CLI (specify-cli, the version recorded in dev_config/speckit-version)
#   5. Copies the project into the WSL file system at ~/projects/fin_chart and generates the android/ and web/ platform files
#   6. Runs flutter pub get and one full check (analyzer + tests + language check)
#   7. Installs the VS Code extensions (WSL side) and opens the project
#
# The .vscode/ and .claude/ settings (which include hooks and tasks that run
# automatically) are not installed; run scripts/install_dev_config.sh yourself afterwards.
#
# Safe to rerun: finished steps are skipped; an already copied project is not
# overwritten (pass --force-copy to overwrite).
# Environment variables: FIN_CHART_DEST (project location), SKIP_ANDROID=1 (skip the Android SDK).
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${FIN_CHART_DEST:-$HOME/projects/fin_chart}"
FLUTTER_DIR="$HOME/development/flutter"
ANDROID_SDK="$HOME/Android/Sdk"
CMDLINE_TOOLS_URL="https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
SPECKIT_VERSION="$(cat "$SRC/dev_config/speckit-version" 2>/dev/null || echo 1.4.3)"
FORCE_COPY=0
[ "${1:-}" = "--force-copy" ] && FORCE_COPY=1

step() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[note] %s\033[0m\n' "$*"; }

if [ -z "${WSL_DISTRO_NAME:-}" ]; then
  warn "This does not look like WSL; continuing, but the script is only tested on Ubuntu / Debian."
fi
if ! command -v apt-get >/dev/null 2>&1; then
  echo "apt-get not found. This script supports Ubuntu / Debian based WSL distributions." >&2
  exit 1
fi

# ---------------------------------------------------------------- 1. System packages
step "1/7 Installing system packages (needs sudo)"
sudo apt-get update
sudo apt-get install -y \
  curl git unzip xz-utils zip rsync python3 ca-certificates \
  libglu1-mesa openjdk-17-jdk

# ---------------------------------------------------------------- 2. Flutter
step "2/7 Installing the Flutter SDK (stable)"
if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  mkdir -p "$(dirname "$FLUTTER_DIR")"
  git clone -b stable --single-branch https://github.com/flutter/flutter.git "$FLUTTER_DIR"
else
  echo "Already present: $FLUTTER_DIR"
fi
export PATH="$FLUTTER_DIR/bin:$PATH"

# Append to ~/.bashrc once. Put it first in PATH so the Windows Flutter is never picked up.
if ! grep -q '# >>> fin_chart dev env >>>' "$HOME/.bashrc" 2>/dev/null; then
  cat >> "$HOME/.bashrc" <<'EOF'

# >>> fin_chart dev env >>>
export PATH="$HOME/development/flutter/bin:$PATH"
export ANDROID_HOME="$HOME/Android/Sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
# <<< fin_chart dev env <<<
EOF
  echo "Added the Flutter / Android SDK paths to ~/.bashrc"
fi

flutter config --no-analytics >/dev/null 2>&1 || true
flutter --version

# ---------------------------------------------------------------- 3. Android
if [ "${SKIP_ANDROID:-0}" = "1" ]; then
  step "3/7 Skipping the Android SDK (SKIP_ANDROID=1)"
else
  step "3/7 Installing the Android command-line tools"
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
    echo "Already present: $ANDROID_SDK/cmdline-tools/latest"
  fi
  export PATH="$ANDROID_SDK/cmdline-tools/latest/bin:$ANDROID_SDK/platform-tools:$PATH"

  # `yes` gets SIGPIPE when the reader exits, so pipefail is off for these lines.
  set +o pipefail
  yes | sdkmanager --licenses >/dev/null
  yes | sdkmanager "platform-tools"
  set -o pipefail

  flutter config --android-sdk "$ANDROID_SDK" >/dev/null
  set +o pipefail
  yes | flutter doctor --android-licenses >/dev/null 2>&1 || true
  set -o pipefail
  echo "The remaining Android platforms / build-tools are downloaded by Gradle on the first APK build."
fi

flutter config --enable-web >/dev/null 2>&1 || true

# ---------------------------------------------------------------- 4. Spec Kit
step "4/7 Installing uv and the Spec Kit CLI (specify-cli $SPECKIT_VERSION)"
export PATH="$HOME/.local/bin:$PATH"
if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi
if [ "$(specify version 2>/dev/null | grep -oE 'CLI Version +[0-9.]+' | grep -oE '[0-9.]+$' || true)" != "$SPECKIT_VERSION" ]; then
  uv tool install --force "specify-cli==$SPECKIT_VERSION"
else
  echo "Already present: specify $SPECKIT_VERSION"
fi

# ---------------------------------------------------------------- 5. Project
step "5/7 Creating the project: $DEST"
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
  # The sample test generated by flutter create refers to a MyApp that does not exist; remove it.
  if [ -f "$DEST/test/widget_test.dart" ] && grep -q 'MyApp' "$DEST/test/widget_test.dart"; then
    rm -f "$DEST/test/widget_test.dart"
  fi
  date '+%Y-%m-%d %H:%M:%S' > "$DEST/.kit-installed"
  echo "Copied the project files to $DEST"
else
  echo "Project files were copied before; keeping the WSL copy (pass --force-copy to overwrite)."
fi
chmod +x "$DEST"/scripts/*.sh 2>/dev/null || true

# Release APKs need the network permission (flutter create only adds it for debug / profile).
manifest="$DEST/android/app/src/main/AndroidManifest.xml"
if [ -f "$manifest" ] && ! grep -q 'android.permission.INTERNET' "$manifest"; then
  sed -i '0,/<application/s//<uses-permission android:name="android.permission.INTERNET"\/>\n    <application/' "$manifest"
  echo "Added the INTERNET permission to AndroidManifest.xml"
fi

cd "$DEST"
if [ ! -d .git ]; then
  git init -q
  echo "Initialized git (nothing committed yet)"
fi

# ---------------------------------------------------------------- 6. Dependencies and checks
step "6/7 flutter pub get and the first check"
flutter pub get
if bash scripts/check.sh; then
  echo "The first check passed."
else
  warn "The first check reported problems; this can happen before the code has run in a real Flutter environment."
  warn "The logs are in $DEST/.dev/logs/; open Claude Code in VS Code and ask it to fix them from the logs."
fi

# ---------------------------------------------------------------- 7. VS Code
step "7/7 VS Code"
if command -v code >/dev/null 2>&1; then
  for ext in Dart-Code.dart-code Dart-Code.flutter anthropic.claude-code; do
    code --install-extension "$ext" --force >/dev/null 2>&1 \
      && echo "Installed extension: $ext" \
      || warn "Installing extension $ext failed; install it manually in VS Code later."
  done
  code "$DEST" || true
else
  warn "The code command was not found. In Windows VS Code press F1 → \"WSL: Open Folder in WSL\" → choose $DEST"
fi

step "Done"
flutter doctor || true
cat <<EOF

Project location (WSL): $DEST
Next:
  1. Open a new terminal (or run source ~/.bashrc) so the PATH changes take effect.
  2. Install the VS Code tasks and Claude Code hooks and skills (they include items that run
     automatically; review dev_config/ first):
       cd $DEST && bash scripts/install_dev_config.sh
  3. After VS Code reloads, allow "automatic tasks" the first time; from then on the previous
     session is shown every time the folder opens.
  4. Open Claude Code in VS Code; it reads the previous session and works according to CLAUDE.md
     and .specify/memory/constitution.md.
  5. Documentation: $DEST/README.md
EOF
