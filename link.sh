#!/bin/bash
# Symlink hand-edited configs from this repo into $HOME (stow-style, no stow).
# App-written files (shell.json, fcitx5/config, git/config) stay copies:
# those apps rewrite via atomic rename, which would replace a symlink.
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
  .config/yazi/keymap.toml
  .config/yazi/yazi.toml
)
DIRS=()
for f in "${FILES[@]}" "${DIRS[@]}"; do
  mkdir -p "$HOME/$(dirname "$f")"
  if [[ -e "$HOME/$f" && ! -L "$HOME/$f" ]]; then
    mv "$HOME/$f" "$HOME/$f.bak.$(date +%s)"
  fi
  ln -sfn "$REPO/$f" "$HOME/$f"
  echo "linked $f"
done

# Plugins with their own repos: clone, do not copy into dotfiles.
clone_plugin() {
  local repo="$1" dir="$HOME/.config/omarchy/plugins/$2"
  if [[ -d "$dir" ]]; then echo "exists $2"; else git clone "https://github.com/snowfox-rubait/$repo.git" "$dir"; fi
}
clone_plugin fcitx5-quickshell-bar-widget fcitx5.input-method
clone_plugin webapp-profile webapp.profiles

clone_plugin omarchy-kanata-layer-indicator kanata.layer-indicator
clone_plugin omarchy-kanata-restart rubait.kanata-restart
# rubait.task lives in the task-idea repo
if [[ -d $HOME/Projects/task-idea ]]; then ln -sfn $HOME/Projects/task-idea/plugin/rubait.task $HOME/.config/omarchy/plugins/rubait.task; fi

# Yazi plugins: monorepo in ~/Projects, symlinked live (edit there = live here).
if [[ -d $HOME/Projects/yazi-plugins ]]; then
  echo "exists yazi-plugins"
else
  git clone "https://github.com/snowfox-rubait/yazi-plugins.git" "$HOME/Projects/yazi-plugins"
fi
mkdir -p "$HOME/.config/yazi/plugins"
for p in pattern-rename exif-metadata image-convert gvfs-mounts archive-tools open-with drag-drop; do
  ln -sfn "$HOME/Projects/yazi-plugins/$p.yazi" "$HOME/.config/yazi/plugins/$p.yazi"
  echo "linked yazi plugin $p"
done
