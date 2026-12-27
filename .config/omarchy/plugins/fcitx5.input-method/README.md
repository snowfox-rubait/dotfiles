# Fcitx5 Input Method Bar Widget for Omarchy

An Omarchy Quickshell bar-widget plugin that displays the active Fcitx5 input method and allows cycling through enabled input methods on click or scroll.

## Features

- **Live IM Indicator**: Shows clean, readable labels for active input methods (e.g. `EN`, `Bijoy`, `Avro`, `Mozc`, `Pinyin`).
- **Live Signal-based Updates**: Subscribes directly to Fcitx5's D-Bus interface (`org.kde.StatusNotifierItem`, `org.fcitx.Fcitx.Controller1`, `com.canonical.dbusmenu`) so hotkey switches (`Super+I`, `Ctrl+Space`) update instantly with zero polling overhead.
- **Interactive Switching**:
  - **Left Click**: Cycle to the next enabled input method.
  - **Right Click**: Launch `fcitx5-configtool`.
  - **Scroll Wheel**: Switch between previous and next input methods.
- **Tooltip Integration**: Shows current input method details, next input method in cycle, and quick tips.

## Installation

```bash
omarchy plugin add https://github.com/omarchy-community/fcitx5-input-method.git --enable
```

Or from a local checkout:

```bash
omarchy plugin add /path/to/omarchy-fcitx5 --enable
```

## Structure

- `manifest.json` - Omarchy plugin descriptor declaring `kinds: ["bar-widget"]`
- `Fcitx5Widget.qml` - Quickshell bar widget extending `BarWidget`
- `Fcitx5Model.js` - D-Bus response parser and label formatter
