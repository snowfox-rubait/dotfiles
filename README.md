# dotfiles

Manually changed configs only, on top of a stock Omarchy install.
Anything identical to the Omarchy default template in
`/usr/share/omarchy/config/` is deliberately not tracked here;
Omarchy recreates it on install/refresh.

## Contents

- `.bashrc` - ble.sh highlighting/autosuggest, chafa presets, bandit()
- `.config/hypr/` - bindings, input, looknfeel, monitors (Lua overrides)
- `.config/omarchy/shell.json`, `extensions/omarchy-menu.jsonc` - bar + menu
- `.config/omarchy/plugins/` - kanata.layer-indicator,
  rubait.kanata-restart, rubait.task
- fcitx5.input-method and webapp.profiles have their own repos
  (fcitx5-quickshell-bar-widget, webapp-profile); link.sh clones them
- `.config/omarchy/hooks/` - post-update and theme-set hooks
- `.config/kanata/kanata.kbd` - keyboard layers
- `.config/git/config`, `.config/fcitx5/config`
- `.config/systemd/user/` - tmux unit

## Restore

Clone to `~/Work/dotfiles` and run `./link.sh`: hand-edited files are
symlinked into `$HOME` (stow-style), so live edits are repo edits.
App-written files (`shell.json`, `fcitx5/config`, `git/config`) stay
copies because those apps rewrite via atomic rename, which would
replace a symlink; copy them over manually. Then reload:
`hyprctl reload`, `omarchy-shell -q shell reloadPlugins`,
`systemctl --user daemon-reload`.

Not included on purpose: browser profiles, credentials, app state,
and anything Omarchy ships by default.
