# dotfiles

Manually changed configs only, on top of a stock Omarchy install.
Anything identical to the Omarchy default template in
`/usr/share/omarchy/config/` is deliberately not tracked here;
Omarchy recreates it on install/refresh.

## Contents

- `.bashrc` - ble.sh highlighting/autosuggest, chafa presets, bandit()
- `.config/hypr/` - bindings, input, looknfeel, monitors (Lua overrides)
- `.config/omarchy/shell.json`, `extensions/omarchy-menu.jsonc` - bar + menu
- `.config/omarchy/plugins/` - fcitx5.input-method, kanata.layer-indicator,
  rubait.kanata-restart, rubait.task, webapp.profiles
- `.config/omarchy/hooks/` - post-update and theme-set hooks
- `.config/kanata/kanata.kbd` - keyboard layers
- `.config/git/config`, `.config/fcitx5/config`
- `.config/systemd/user/` - movetopc-tunnel, tmux units

## Restore

Copy the tree over `$HOME` (back up first), then reload:
`hyprctl reload`, `omarchy-shell -q shell reloadPlugins`,
`systemctl --user daemon-reload`.

Not included on purpose: browser profiles, credentials, app state,
and anything Omarchy ships by default.
