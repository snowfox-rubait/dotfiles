# mounts.yazi

Mount, unmount, and jump to GVFS locations (SMB, NFS, SFTP, FTP,
WebDAV, MTP, encrypted drives, ...) from inside Yazi by wrapping
`gio mount`. Written in-house; replaces the deprecated upstream
`gvfs.yazi` (2,585 lines, unmaintained) with a thin plugin that only
does what this setup needs.

## Requirements

- `gio` + GVFS backends for the protocols you use — Arch packages
  `gvfs`, `gvfs-smb`, `gvfs-nfs`, `gvfs-mtp`, ...
- `avahi-browse` (Arch package `avahi`) for network discovery (`b d`)
- A D-Bus session (normal desktop session; GVFS needs it)

## Keys (`b` prefix = browse mounts)

- `b m` — mount picker: mountable volumes/drives + saved URIs +
  already-mounted locations; mounts, then jumps to the mountpoint
- `b u` — unmount picker
- `b U` — eject / force-unmount picker (asks first)
- `b a` / `b e` / `b r` — add / edit / remove a saved mount URI
- `b j` — jump to an already-mounted location
- `b b` — jump back to where you were before the last `b m`/`b j`
  (remembered in memory only; resets when Yazi restarts)
- `b d` — discover SMB/NFS/WebDAV services via Avahi, then mount now
  or save as a URI

Pickers are keyed `1-9a-z` (max 35 entries shown; a warning says if
the list was truncated).

## Passwords

`gio mount` runs with the Yazi UI hidden and the terminal inherited,
so its username/password/domain prompts (and LUKS unlock prompts via
udisks) appear in the terminal for you to type into.
GVFS/gnome-keyring then offers to remember the password. This plugin
never sees, passes, or logs a password.

Saved URIs live in `~/.config/yazi/mounts.private` (created mode
`0600`, one URI per line, `#` comments allowed). It is **local-only
and not tracked in dotfiles** — it reveals server/share names.
URIs must never contain a password: `smb://user@server/share` is
fine, `smb://user:pass@server/share` is rejected by validation.

## Notes / limits

- Discovery (`b d`) builds a base URI like `smb://host/` — for SMB,
  mounting that lists the server's shares in GVFS; use `b e` to edit
  a saved URI down to `smb://user@host/share` once you know it.
- GVFS mounts live under `/run/user/<uid>/gvfs/` behind FUSE: fine
  for browsing, slower for bulk transfer. For a permanent NAS share,
  prefer a kernel mount via fstab/systemd automount (design pending
  share details) and just browse the directory — `g m` still cds to
  `/run/media/$USER` as a no-plugin fallback.
- `yazi.toml` disables preloaders/previewers under the GVFS and
  `/run/media` paths so slow mounts don't freeze previews (folder
  preview still works).
- Trash may not work on some protocols (e.g. MTP); use permanent
  delete (`D`) there.
