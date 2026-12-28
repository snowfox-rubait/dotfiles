# dotfiles

Manually changed configs only, on top of a stock Omarchy install.
Anything identical to the Omarchy default template in
`/usr/share/omarchy/config/` is deliberately not tracked here;
Omarchy recreates it on install/refresh.

## Contents

- `.bashrc` - ble.sh highlighting/autosuggest, chafa presets, bandit()
- `.config/hypr/` - bindings, input, looknfeel, monitors (Lua overrides)
- `.config/omarchy/shell.json`, `extensions/omarchy-menu.jsonc` - bar + menu
- No plugins are vendored here. Each custom plugin has its own repo
  and link.sh clones/links them: fcitx5-quickshell-bar-widget,
  webapp-profile, omarchy-kanata-layer-indicator,
  omarchy-kanata-restart, and rubait.task from task-idea
- `.config/omarchy/hooks/` - post-update and theme-set hooks
- `.config/kanata/kanata.kbd` - keyboard layers
- `.config/yazi/keymap.toml` - `g m` mounted media, `g p` Projects, `R` pattern batch rename, `M` metadata menu (view/edit/strip), `C` image convert menu (png/jpg/webp/avif/custom), `b` mounts menu (GVFS mount/unmount/jump/discover), `e` archive menu (compress/extract/list/test), `O` GTK app chooser (`<A-O>` native picker)
- `.config/yazi/yazi.toml` - noop preloaders/previewers under GVFS + `/run/media` paths (slow mounts cannot freeze previews)
- `.config/yazi/plugins/` - custom `pattern-rename.yazi` + `metadata.yazi` + `image-convert.yazi` + `mounts.yazi` + `archive-tools.yazi` + `open-with.yazi` (metadata needs `exiftool`, Arch pkg `perl-image-exiftool`; convert needs `magick`, Arch pkg `imagemagick`; mounts needs `gio`/GVFS backends + `avahi`, saved URIs stay local in `~/.config/yazi/mounts.private`, never in this repo; permanent-share automount design pending share details; archive needs `7z`/`tar`, passwords prompt in terminal, never argv; open-with needs `python-gobject` + `gtk4`, system mimeapps registry, no file-manager dependency)
- `.config/git/config`, `.config/fcitx5/config`
- `.config/systemd/user/` - tmux unit

## Restore

Clone to `~/Work/dotfiles` and run `./link.sh`: hand-edited files are
symlinked into `$HOME` (stow-style), so live edits are repo edits.
App-written files (`shell.json`, `fcitx5/config`, `git/config`) stay
copies because those apps rewrite via atomic rename, which would
replace a symlink; copy them over manually, and run ./sync.sh before committing to refresh the copies from live. Then reload:
`hyprctl reload`, `omarchy-shell -q shell reloadPlugins`,
`systemctl --user daemon-reload`.

Not included on purpose: browser profiles, credentials, app state,
and anything Omarchy ships by default.
