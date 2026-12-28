# image-convert.yazi

Convert images to another format in Yazi via ImageMagick (`magick`).
Written in-house; replaces the upstream `atareao/convert` plugin, which
only accepted jpg/png/webp sources and aborted the whole batch on the
first name collision.

## Requirements

- `magick` — Arch package `imagemagick`

## Keys (selected files, else hovered)

- `C p` — convert to PNG
- `C j` — convert to JPG
- `C w` — convert to WebP
- `C a` — convert to AVIF
- `C c` — convert to a custom extension (validated against magick writable formats; output format verified with identify) (prompted, e.g. `tif`, `jxl`)

## Behavior

- Any source format `magick` can read; no extension whitelist. Files
  magick cannot read fail individually and are listed in the summary —
  the rest of the batch still converts.
- Output lands next to the source with the extension swapped
  (`photo.jpeg` → `photo.jpg`). Existing destinations are **skipped,
  never overwritten**; files already in the target format and
  directories are skipped too. The summary notification reports
  converted / skipped (with reasons) / failed counts.
- Only the **first frame/page** is converted (magick input `[0]`), so
  animated GIF/WebP and PDFs produce exactly one output file.
- JPG/WebP/AVIF use `-quality 90`. JPG flattens transparency onto a
  white background. Metadata is preserved (no `-strip`).

Custom extensions are validated against `magick -list format` writable
formats: unknown extensions (e.g. `.haw`) are refused instead of silently
copying the source format under a new name. Every output is verified with
`magick identify` and the summary reports e.g. `(JPEG verified)`.
