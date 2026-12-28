# archive-tools.yazi

Compress, extract, list, and test archives from Yazi. Custom plugin,
no upstream dependency. Requires `7z` (Arch `7zip`), GNU `tar`, and
`zstd`/`xz`/`gzip`/`bzip2` for the tar formats.

## Keys (`e` prefix)

| Key   | Action                                              |
|-------|-----------------------------------------------------|
| `e c` | Compress selected (else hovered) with dialog flow   |
| `e x` | Extract archive(s) to a folder named after the stem |
| `e X` | Extract archive(s) here (into cwd)                  |
| `e l` | List archive contents in `less`                     |
| `e t` | Test archive integrity                              |

Native Yazi archive browsing/opening is untouched.

## Compress flow

Name (prefilled, no extension) → format → encryption → split size →
compression level. Archive is created in the cwd with clean relative
member paths; symlinks are stored as symlinks (`7z -snl`, tar default).

| Format    | Encryption          | Splitting | Engine |
|-----------|---------------------|-----------|--------|
| `7z`      | AES-256, + optional header encryption (hides filenames) | yes | 7z |
| `zip`     | AES-256             | yes       | 7z `-tzip -mem=AES256` |
| `tar.zst` | no                  | no        | tar + zstd |
| `tar.xz`  | no                  | no        | tar + xz |
| `tar.gz`  | no                  | no        | tar + gzip |
| `tar.bz2` | no                  | no        | tar + bzip2 |
| `tar`     | no                  | no        | tar |

Refused combinations abort with a clear notification: tar formats
cannot encrypt or split (wrap a tar in 7z if you need either).
Split sizes look like `100m`, `2g`, `500k`, or plain bytes; volumes
are named `name.7z.001`, `name.7z.002`, ...

**Passwords are never passed as arguments.** The plugin passes a bare
`-p` and 7z prompts on the terminal (the UI hides and hands the
terminal over, so progress bars and prompts work; Ctrl-C cancels).
The plugin never sees the password.

**Collisions are explicit.** `7z a` would silently *append* to an
existing archive and tar would overwrite, so existing destination
files (including old split volumes) are listed in a confirm dialog
and deleted only if you confirm.

Unencrypted archives are test-verified after creation. Encrypted ones
are not (verification would re-prompt for the password); use `e t`.

## Extract / list / test

Selected archives (else hovered). Split archives: select the `.001`
part; selecting `.002`+ is skipped with a note. `e x` creates
`cwd/<stem>/` and asks before extracting into a non-empty folder.
Password prompts happen in the terminal via 7z. Path traversal:
7z sanitizes `../` members by default and GNU tar strips leading `/`
and refuses `..` members by default; still, only extract archives
you trust.

## Known limits

- **No RAR creation** (no `rar` binary; it is proprietary). `.rar`
  extraction/list/test works via 7z.
- Splitting and encryption are 7z/zip-only (see matrix).
- Encrypted archives are not auto-verified after creation.

Note: named `archive-tools` because Yazi ships a built-in `archive`
previewer plugin; a user plugin named `archive` is shadowed by it
(`attempt to call a nil value (function 'entry')`).
