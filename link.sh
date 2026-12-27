#!/bin/bash
# Symlink hand-edited configs from this repo into $HOME (stow-style, no stow).
# App-written files (shell.json, fcitx5/config, git/config) stay copies:
# those apps rewrite via atomic rename, which would replace a symlink.
# fcitx5.input-method and webapp.profiles are clones with their own .git.
set -euo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
FILES=(
  .bashrc
  .config/hypr/bindings.lua
  .config/hypr/input.lua
  .config/hypr/looknfeel.lua
  .config/hypr/monitors.lua
  .config/kanata/kanata.kbd
  .config/omarchy/extensions/omarchy-menu.jsonc
  .config/omarchy/hooks/theme-set.d/firefox-theme.sh
  .config/omarchy/hooks/theme-set.d/10-owe-sync
  .config/systemd/user/tmux.service
)
DIRS=(
  .config/omarchy/plugins/rubait.kanata-restart
  .config/omarchy/plugins/rubait.task
  .config/omarchy/plugins/kanata.layer-indicator
)
for f in "${FILES[@]}" "${DIRS[@]}"; do
  mkdir -p "$HOME/$(dirname "$f")"
  if [[ -e "$HOME/$f" && ! -L "$HOME/$f" ]]; then
    mv "$HOME/$f" "$HOME/$f.bak.$(date +%s)"
  fi
  ln -sfn "$REPO/$f" "$HOME/$f"
  echo "linked $f"
done
