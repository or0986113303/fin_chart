#!/usr/bin/env bash
# Pull the Spec Kit skills that `specify` wrote into .claude/skills/ back into
# dev_config/claude/skills/, the source of truth that scripts/install_dev_config.sh
# mirrors into .claude/. Run it after `specify init`, `specify integration upgrade`,
# `specify self upgrade` + re-init, or `specify extension add|remove`.
#
# Only speckit-* skill directories are touched; other skills in dev_config/ are
# left alone. speckit-* directories that no longer exist in .claude/skills/ are
# removed from dev_config/. The installed Spec Kit version is recorded in
# dev_config/speckit-version.
#
# Usage: scripts/speckit_sync.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

command -v rsync >/dev/null || { echo "[speckit-sync] rsync is required (sudo apt install rsync)." >&2; exit 1; }
[ -d .claude/skills ] || { echo "[speckit-sync] .claude/skills/ not found; run specify init first." >&2; exit 1; }

version="$(python3 -c 'import json; print(json.load(open(".specify/init-options.json"))["speckit_version"])')"

mkdir -p dev_config/claude/skills
# --delete only removes paths matched by the include rules, so non-speckit
# skills in dev_config/ are protected.
rsync -r -l --checksum --delete --itemize-changes \
  --include='/speckit-*/' --include='/speckit-*/**' --exclude='*' \
  .claude/skills/ dev_config/claude/skills/ | sed 's/^/  /'
echo "$version" > dev_config/speckit-version

echo "[speckit-sync] dev_config/claude/skills/ now matches Spec Kit $version."
echo "Review with: git status dev_config/ && git diff dev_config/"
echo "Template overrides in .specify/templates/overrides/ are not updated automatically;"
echo "merge upstream template changes into them by hand after an upgrade."
