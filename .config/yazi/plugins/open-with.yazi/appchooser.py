#!/usr/bin/env python3
"""GTK AppChooserDialog launcher for the Yazi open-with plugin.

Usage: appchooser.py FILE [FILE...]
       appchooser.py --self-test

Shows Gtk.AppChooserDialog for the content type of the first file
(content-sniffed, so misnamed files still get the right apps), then
launches the chosen application with all files. The application list
and defaults come from the system mimeapps registry -- the same data
behind `gio mime` and file-manager "Open With" dialogs.

Requires: python-gobject, gtk4.
"""

import os
import sys


def guess_content_type(path):
    """Content type of path, sniffed from file bytes when possible.

    Directories map to inode/directory so file managers are offered.
    Unknown types fall back to application/octet-stream; the dialog
    then lists a broad set of applications.
    """
    from gi.repository import Gio

    if os.path.isdir(path):
        return "inode/directory"
    data = None
    try:
        with open(path, "rb") as f:
            data = f.read(4096)
    except OSError:
        pass
    ctype, _uncertain = Gio.content_type_guess(os.path.basename(path), data)
    return ctype or "application/octet-stream"


def self_test():
    import tempfile

    from gi.repository import Gio  # noqa: F401  (import check)

    png = bytes.fromhex(
        "89504e470d0a1a0a0000000d4948445200000001000000010806000000"
        "1f15c4890000000a49444154789c63000100000500010d0a2db400000000"
        "49454e44ae426082"
    )
    cases = []
    with tempfile.TemporaryDirectory() as td:
        def make(name, data):
            p = os.path.join(td, name)
            with open(p, "wb") as f:
                f.write(data)
            return p

        cases.append((make("pic.png", png), "image/png"))
        # Misnamed: PNG bytes, unknown extension -> still image/png.
        cases.append((make("pic.haw", png), "image/png"))
        cases.append((make("note.txt", b"hello world\n"), "text/plain"))
        cases.append((make("blob.zzzqq", b"\x01\x02\x03\x04"),
                      "application/octet-stream"))
        os.mkdir(os.path.join(td, "somedir"))
        cases.append((os.path.join(td, "somedir"), "inode/directory"))

        failed = 0
        for path, want in cases:
            got = guess_content_type(path)
            ok = got == want
            failed += 0 if ok else 1
            print(f"{'ok' if ok else 'FAIL'}: {os.path.basename(path)}"
                  f" -> {got} (want {want})")
    print("self-test:", "PASS" if failed == 0 else f"{failed} FAILED")
    return 1 if failed else 0


def main(argv):
    if argv and argv[0] == "--self-test":
        return self_test()
    if not argv:
        print("usage: appchooser.py FILE [FILE...]", file=sys.stderr)
        return 2

    import gi

    gi.require_version("Gtk", "4.0")
    from gi.repository import Gio, GLib, Gtk

    paths = [os.path.abspath(p) for p in argv]
    content_type = guess_content_type(paths[0])

    app = Gtk.Application(application_id="org.yazi.open-with")
    result = {"code": 0}

    def fail(message):
        print(f"appchooser: {message}", file=sys.stderr)
        result["code"] = 1
        alert = Gtk.AlertDialog(message="Open With failed", detail=message)
        alert.show(None)

    def on_activate(application):
        dialog = Gtk.AppChooserDialog.new_for_content_type(
            None, Gtk.DialogFlags.MODAL, content_type
        )
        dialog.set_application(application)
        name = os.path.basename(paths[0])
        if len(paths) > 1:
            name += f" (+{len(paths) - 1} more)"
        dialog.set_heading(f"Open {name} with")
        widget = dialog.get_widget()
        widget.set_show_default(True)
        widget.set_show_recommended(True)
        widget.set_show_fallback(True)
        widget.set_show_other(True)
        # Gtk4's widget shows the current default but has no
        # set-as-default checkbox; add our own.
        default_check = Gtk.CheckButton(
            label=f"Set as default for {content_type} files"
        )
        default_check.set_margin_start(12)
        default_check.set_margin_top(6)
        default_check.set_margin_bottom(6)
        dialog.get_content_area().append(default_check)

        def on_response(dlg, response):
            if response == Gtk.ResponseType.OK:
                info = dlg.get_app_info()
                if info is None:
                    fail("No application selected.")
                else:
                    if default_check.get_active():
                        try:
                            info.set_as_default_for_type(content_type)
                        except GLib.Error as e:
                            fail(f"Could not set default: {e.message}")
                    files = [Gio.File.new_for_path(p) for p in paths]
                    try:
                        info.launch(files, Gio.AppLaunchContext())
                    except GLib.Error as e:
                        fail(f"Could not launch {info.get_name()}: {e.message}")
            dlg.close()
            application.quit()

        dialog.connect("response", on_response)
        dialog.present()

    app.connect("activate", on_activate)
    app.run([])
    return result["code"]


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
