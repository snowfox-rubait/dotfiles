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
