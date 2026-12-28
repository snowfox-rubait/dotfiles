# Omarchy environment (OMARCHY_PATH + PATH), needed even for non-interactive shells
[[ -r /usr/share/omarchy/default/bash/env-bootstrap ]] && source /usr/share/omarchy/default/bash/env-bootstrap
export PATH="$HOME/.local/bin:$PATH"

# If not running interactively, don't do anything else (leave this above the rc source)
[[ $- != *i* ]] && return

# ble.sh: syntax highlighting + fish-style autosuggestions (2026-12-27)
[[ -r /usr/share/blesh/ble.sh ]] && source /usr/share/blesh/ble.sh --attach=none

# All the default Omarchy aliases and functions
# (don't mess with these directly, just overwrite them here!)
source "$OMARCHY_PATH/default/bash/rc"

# Add your own exports, aliases, and functions here.
#
# Make an alias for invoking commands you use constantly
# alias p='python'

# Personal shell functions (salvaged from old dotfiles common_shell.sh, 2026-12-27)
# Chafa image presets; part/land and part-nl/land-l were duplicates, kept as aliases.
_chafa() {
  [[ $# -ge 1 ]] || { echo "Usage: <preset> <image>" >&2; return 1; }
  local file="$1"; shift
  printf "\033[?2026h"
  chafa "$@" "$file"
  printf "\033[?2026l"
}
part()       { _chafa "$1" -f symbols --symbols=sextant --colors=full --work=9 --stretch --dither=diffusion --size="$(tput cols)x$(tput lines)"; }
alias land=part
part-n()     { _chafa "$1" -f symbols --symbols=sextant --colors=full --work=9 --dither=diffusion --size=154x; }
part-l()     { _chafa "$1" -f symbols --symbols=sextant --colors=full --work=9 --dither=diffusion --size=x175; }
part-nl()    { _chafa "$1" -f symbols --symbols=sextant --colors=full --work=9 --dither=diffusion --size="$(tput cols)x"; }
alias land-l=part-nl
land-n()     { _chafa "$1" -f symbols --symbols=sextant --colors=full --work=9 --dither=diffusion --size="x$(tput lines)"; }
part-ultra() { _chafa "$1" -f symbols --symbols all --colors full --color-space din99d --work=9 --dither fs --dither-grain 1x1 --size 1876x; }
part-max()   { _chafa "$1" -f symbols --symbols all --colors full --color-space din99d --work=9 --dither fs --dither-grain 1x1 --size 154x; }
land-max()   { _chafa "$1" -f symbols --symbols all --colors full --color-space din99d --work=9 --dither fs --dither-grain 1x1 --size="x$(tput lines)"; }

bandit() {
  [[ -n "$1" ]] || { echo "Usage: bandit <level_number>"; return 1; }
  ssh "bandit$1@bandit.labs.overthewire.org" -p 2220
}

# Yazi: on quit, cd the shell to Yazi's final directory (active tab).
# Official --cwd-file mechanism; keyboard-shortcut launches unaffected.
yazi() {
  local tmp cwd
  tmp="$(mktemp -t yazi-cwd.XXXXXX)" || { command yazi "$@"; return; }
  command yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d "" cwd < "$tmp"
  [[ -n $cwd && $cwd != "$PWD" ]] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}
alias y=yazi

# Attach ble.sh after prompt/aliases are set up
[[ ${BLE_VERSION-} ]] && ble-attach
