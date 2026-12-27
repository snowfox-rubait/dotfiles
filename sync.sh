#!/bin/bash
# Refresh app-written config copies from live $HOME into this repo.
# These apps rewrite via atomic rename, so they cannot be symlinks;
# run this before committing to catch drift.
set -euo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
for f in .config/omarchy/shell.json .config/fcitx5/config .config/git/config; do
  cp "$HOME/$f" "$REPO/$f"
  echo "synced $f"
done
git -C "$REPO" diff --stat
