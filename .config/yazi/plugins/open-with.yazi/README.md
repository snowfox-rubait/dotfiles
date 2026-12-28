# open-with.yazi

"Open With" for Yazi using the real **GTK AppChooserDialog** — the same
dialog file managers show, fed by the system mimeapps registry (the data
behind `gio mime`). No dependency on Folio or any other file manager;
defaults set here apply system-wide.

## Requirements

- `python-gobject` and `gtk4` (Arch packages of the same names)
- A graphical session (Wayland/X11) — the dialog inherits
  `WAYLAND_DISPLAY`/`DISPLAY` from Yazi's environment

## Keybind

```toml
[[mgr.prepend_keymap]]
on = ["O"]
run = "plugin open-with"
desc = "Open with... (GTK app chooser)"

[[mgr.prepend_keymap]]
on = ["<A-O>"]
run = "open --interactive"
desc = "Open with... (Yazi native picker)"
```

## Behavior

- Operates on selected files, else the hovered file. The dialog is
  based on the **first** file's content type; the chosen app is launched
  with **all** files.
- Content type is **sniffed from file bytes**, so a misnamed file
  (e.g. PNG data in `pic.haw`) still offers image applications.
- Unknown types (`application/octet-stream`) show a broad app list.
- Directories offer file managers (`inode/directory`).
- Current default is shown first. Tick "Set as default for … files"
  before confirming to record the chosen app as the new default in the
  mimeapps registry (`set_as_default_for_type`).
- Yazi does not block while the dialog is open. Launch failures are
  reported in a GTK alert dialog, never silently.
- Cancel/close exits quietly.

## Files

- `main.lua` — Yazi glue: collects targets, spawns the helper detached
- `appchooser.py` — PyGObject/Gtk4 dialog + launch
  (`appchooser.py --self-test` checks content-type guessing headlessly)
