# Web App Profiles for Omarchy

A native [Omarchy](https://omarchy.org/) Quickshell plugin that lets you assign dedicated Chromium browser profiles to your web apps — so WhatsApp always opens in your personal profile, GitHub in your work profile, and Gmail in your university profile.

---

## Features

- **Native Quickshell UI**: A modern, hardware-accelerated modal dialog matching your active Omarchy theme colors, fonts, and Hyprland corner radius.
- **Auto-Detection**: Reads profiles, avatars, and names dynamically from Chromium/Chrome/Brave's `Local State` JSON.
- **Smart Launching**:
  - Apps with saved profiles launch directly in 0ms with zero popup or terminal windows.
  - Apps without a saved profile summon the native Quickshell selector.
- **Quick Shortcuts**:
  - Press `1`, `2`, `3` ... on your keyboard to instantly select a profile.
  - `↑` / `↓` arrow keys to navigate, `Enter` to open, `Space` to toggle "Remember choice", `Esc` to cancel.
  - Mouse hover and click support.

---

## Installation

```bash
omarchy plugin add https://github.com/<your-username>/omarchy-webapp-profile.git --enable
```

Or from local source:

```bash
cd omarchy-webapp-profile
./install.sh
```

---

## How It Works

1. `omarchy-launch-webapp-profile` acts as a drop-in wrapper for `omarchy-launch-webapp` in `.desktop` entries.
2. Saved profiles are stored cleanly in `~/.config/omarchy/webapp-profiles.conf`.
3. To reset or clear saved assignments, run:
   ```bash
   omarchy-webapp-reset-profile
   ```

---

## License

MIT
