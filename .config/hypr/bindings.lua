-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")
o.bind("SUPER + I", "Switch input method", "omarchy-fcitx5-cycle")
o.bind("SUPER + SHIFT + I", "Switch input method (previous)", "omarchy-fcitx5-cycle --prev")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Unbind unwanted preinstalled web apps:
hl.unbind("SUPER + SHIFT + C")        -- was: Calendar (HEY)
hl.unbind("SUPER + SHIFT + E")        -- was: Email (HEY)
hl.unbind("SUPER + SHIFT + ALT + E")  -- was: New email (HEY)
hl.unbind("SUPER + SHIFT + A")        -- was: ChatGPT
hl.unbind("SUPER + SHIFT + ALT + A")  -- was: Grok
hl.unbind("SUPER + SHIFT + G")        -- was: Signal
hl.unbind("SUPER + SHIFT + P")        -- was: Google Photos
hl.unbind("SUPER + SHIFT + S")        -- was: Google Maps
hl.unbind("SUPER + SHIFT + CTRL + G") -- was: Google Messages
hl.unbind("SUPER + SHIFT + ALT + G")  -- was: WhatsApp

-- Telegram Desktop (swapped with WhatsApp 2026-12-25; was Super + Shift + Alt + G):
o.bind("SUPER + SHIFT + G", "Telegram Desktop", { launch = "telegram-desktop" })

-- WhatsApp via ZapZap (focus-or-launch; was Chromium webapp, swapped 2026-12-25):
o.bind("SUPER + SHIFT + ALT + G", "WhatsApp", { launch = "zapzap", focus = "^com\\.rtosta\\.zapzap$" })

-- Make btop / Task Manager discoverable in Keybindings menu (Super + K):
hl.unbind("SUPER + CTRL + T")
o.bind("SUPER + CTRL + T", "Activity (btop / Task Manager)", { tui = "btop" })

-- Reorder windows inside a group (SUPER + CTRL + SHIFT + LEFT/RIGHT):
o.bind("SUPER + CTRL + SHIFT + LEFT", "Move grouped window left", hl.dsp.group.move_window("b"))
o.bind("SUPER + CTRL + SHIFT + RIGHT", "Move grouped window right", hl.dsp.group.move_window("f"))

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

-- Default coding agent:
hl.unbind("SUPER + SHIFT + CTRL + A")
o.bind("SUPER + SHIFT + CTRL + A", "Agent", os.getenv("HOME") .. "/.local/bin/omarchy-agent --pick")

-- File manager (replace default Nautilus with Yazi):
hl.unbind("SUPER + SHIFT + F")
o.bind("SUPER + SHIFT + F", "File manager (Yazi)", { tui = "yazi" })

-- Firefox Neovim Browser (moved for task capture):
o.bind("SUPER + ALT + N", "Firefox Neovim", { launch = "firefox-neovim" })

-- Task capture (tq + Taskwarrior, rubait.task plugin):
o.bind("SUPER + N", "Task capture", "omarchy-shell shell toggle rubait.task")

-- Bitwarden (replaces default 1Password on SUPER + SHIFT + SLASH):
o.rebind("SUPER + SHIFT + SLASH", "Bitwarden", { launch = "bitwarden-desktop" })


-- Browser (private) alias on Return (added 2026-12-27; default chord is SUPER + SHIFT + ALT + B):
o.bind("SUPER + SHIFT + ALT + RETURN", "Browser (private)", { omarchy = "browser --private" })
