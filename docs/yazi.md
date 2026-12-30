# Yazi setup

Personal Yazi configuration on top of Omarchy. Yazi 26.9.1. Restart Yazi
after any config/plugin change to load it.

- Keybinds: `.config/yazi/keymap.toml` in this repo, symlinked live to
  `~/.config/yazi/keymap.toml` by `link.sh`.
- Preview guards + open-with fallback rule: `.config/yazi/yazi.toml`,
  symlinked live the same way.
- Plugins: [snowfox-rubait/yazi-plugins](https://github.com/snowfox-rubait/yazi-plugins)
  (local clone `~/Projects/yazi-plugins`); `link.sh` clones it if
  missing and symlinks each plugin into `~/.config/yazi/plugins/`, so
  editing the monorepo is live, no copying. Each plugin's README there
  is its user manual. No upstream plugins installed (`ya pkg list` is
  empty).
- Saved mount URIs (private, not in any git repo):
  `~/.config/yazi/mounts.private` (mode 0600).
- Press `~` or `F1` inside Yazi for the full searchable keybind help.
  Pressing a prefix key (`g`, `b`, `e`, `M`, `C`, `<`) shows a
  which-key popup listing its chords. Keys are case-sensitive:
  `g d` ≠ `g D`. The popup grows automatically as binds are added — no
  hard cap, but past ~15 entries under one prefix it stops being
  glanceable; group with nested chords (e.g. `g w p`) if it gets there.
  `[which]` in `yazi.toml` only controls popup sorting, not size, and
  long descriptions truncate per column — keep `desc` strings short.

## Keybind cheat sheet

| Key | Action | Manual |
|---|---|---|
| `g m` | Go to mounted media (`/run/media/$USER`) | — |
| `g p` | Go to `~/Projects` | — |
| `g D` | Go to `~/Documents` (`g d` is Downloads, Yazi default) | — |
| `R` | Batch rename by pattern (menu: `n` numbering, `p` prefix, `s` suffix, `f` find/replace, `c` case, `e` extension) | pattern-rename |
| `M v` / `M e` / `M g` / `M x` | Metadata: view / edit field / strip GPS / strip all | exif-metadata |
| `C p` / `C j` / `C w` / `C a` / `C c` | Convert image to PNG / JPG / WebP / AVIF / custom format | image-convert |
| `b m` / `b u` / `b U` | Mount picker + jump / unmount / eject-force | gvfs-mounts |
| `b a` / `b e` / `b r` | Add / edit / remove saved mount URI | gvfs-mounts |
| `b j` / `b b` / `b d` | Jump to mounted / jump back / discover network shares | gvfs-mounts |
| `e c` | Compress (format/encryption/split dialog) | archive-tools |
| `e x` / `e X` | Extract to folder / extract here | archive-tools |
| `e l` / `e t` | List archive contents / test integrity | archive-tools |
| `O` | Open with... (GTK app chooser, system mimeapps registry) | open-with |
| `<A-O>` | Open with... (Yazi native picker) | open-with |
| `<d` / `<D` | Drag out (ripdrag popup) / drag in here | drag-drop |
| `u` / `U` | Disk usage (disktree): current dir / hovered dir (parent if file) | — |

Manuals: https://github.com/snowfox-rubait/yazi-plugins (per-plugin
README). Native binds worth remembering: `r` rename (single inline,
multi opens `$EDITOR`), `d` trash, `D` permanent delete, `g t` browse
trash, `Space` select, `y`/`x`/`p` copy/cut/paste, `.` hidden files,
`q` quit, `,` sort prefix.

## Navigation bookmarks (`g` menu)

Simple `cd` binds in `keymap.toml`: `g m` mounted media (pre-existing),
`g p` Projects, `g D` Documents. Case-sensitive; native `g d`
Downloads and `g t` trash untouched.

## Shell cwd wrapper (`yazi` / `y` in terminal)

`.bashrc` wraps `yazi` (alias `y`) with the official `--cwd-file`
mechanism: quit Yazi and the shell cds to Yazi's final directory
(active tab if multiple). Keyboard-shortcut launches are unaffected.
Confirmed working 2026-12-28, including multi-tab quit (2026-12-30).

## Delete behavior (native, unchanged — decided 2026-12-28)

- `d` — trash to freedesktop trash (`~/.local/share/Trash`), confirmed,
  async/cancellable.
- `D` — permanent delete, confirmed.
- `g t` — browse/restore trash via native trash VFS.
- No undo key; no age-based auto-cleanup (would need `trash-cli`, not
  installed).
- Keep native delete; the future rsync queue covers copy/move only.
  On some GVFS protocols (e.g. MTP) trash may not work — use `D` there.

## yazi.toml notes

- Noop preloaders/previewers under `/run/user/1000/gvfs/**` and
  `/run/media/test/**` so browsing a slow mount cannot freeze Yazi on
  thumbnailing (folder preview kept). Field is `url` in 26.9.1.
- Fallback opener rule (`open`/`edit`/`reveal` for `url = "*"`) so
  files no default rule matches still get sane choices in the native
  picker; Enter/`o` unchanged.

## Disk usage (`u` / `U`)

Summon [disktree](https://github.com/tobi/disktree) (Omarchy-packaged
GUI treemap, already installed) detached, so Yazi stays live: `u`
scans the current directory, `U` the hovered directory (parent dir if
a file is hovered). Mark/review/trash inside disktree; Yazi's watcher
refreshes the listing after deletions. No cd-back into Yazi. If
disktree is missing, a desktop notification says so. Native `m s`
(size linemode) + `, s` (sort by size) cover the quick glance; dir
sizes there are not recursive totals.

## Requirements installed for this setup

`perl-image-exiftool` (metadata), `disktree` (disk usage `u`/`U`),
`resvg` (Yazi SVG preview shells out
to it; without it: "Failed to start 'resvg'"), `ripdrag` (AUR,
drag-out), plus the per-plugin requirements in each manual.

## Troubleshooting

- **Binds/plugins not loading** → restart Yazi; check
  `~/.config/yazi/` symlinks point into this repo (keymap/yazi.toml)
  and `~/Projects/yazi-plugins` (plugins).
- **Menu text truncated in popup** → which-key truncates long
  descriptions per column; shorten `desc` strings.
- Plugin-specific issues: see the Troubleshooting section of each
  plugin manual in yazi-plugins.

## History

Built 2026-12-28. Dotfiles commits: `60abfb0` keymap, `d55d881`
rename+metadata, `312e71f` image-convert, `7134da4` mounts, `2b2518e`
archive, `cc09ff3` `g D`, `978f2d2` menu text fix, `ea0670f` live-test
fix round, `f15f1ae` open-with, `93074de` cwd wrapper, `a1b069b`
plugins moved to monorepo, `a375837` drag-drop binds, `223e4cf`
Hyprland drag popup rule, `0bfefdd` this guide, `1df38ed` disktree
`u`/`U`. Plugin code history is in yazi-plugins.

## Status (2026-12-30)

Confirmed in daily use: navigation, pattern rename, metadata, image
convert, open-with `O`, drag-drop both ways (incl. browser image and
GitHub file-anchor drops; page links rejected by policy), cwd
wrapper incl. multi-tab, disk usage via disktree. Still to test:
archive deep paths + workflow-jank specifics, mounts against a real
share (no NAS yet). Not built: rsync queue, duplicate finder,
custom-command output display, systemd automount (needs share
details), optional what-size in-list sizes. awesome-yazi PR after
implementation and testing finish.
