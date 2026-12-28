# metadata.yazi

View and edit file metadata in Yazi via `exiftool`.

## Requirements

- `exiftool` — Arch package `perl-image-exiftool`
  (`pkexec pacman -S perl-image-exiftool`)
- `less` for the view pager

## Keys (selected files, else hovered)

- `M v` — view full exiftool output in a pager
- `M e` — edit a field: Title, Description, Artist/Author, Copyright,
  DateTimeOriginal, Keywords, Comment, or a custom tag name.
  Empty value deletes the tag.
- `M g` — strip GPS metadata (confirm dialog)
- `M x` — strip ALL metadata (confirm dialog, unrecoverable)

## Policy

Every write uses `-overwrite_original`: exiftool does **not** leave
`<file>_original` backups. Change the flag in `main.lua` if you want
backups back.

Edit/strip refuse files whose extension is not a known exiftool-writable
type (jpg/png/tiff/webp/mp4/pdf/...), so metadata is never written into
misnamed files (e.g. PNG bytes named `.haw`). View works for any file.
Requires `perl-image-exiftool` (Arch) for all modes.
