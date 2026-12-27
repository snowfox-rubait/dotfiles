#!/bin/bash

# Install omarchy-webapp-profile plugin and patch desktop launchers.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/bin"
APPS_DIR="$HOME/.local/share/applications"

echo -e "\e[32mInstalling Web App Profiles Plugin for Omarchy...\n\e[0m"

# 1. Install binaries into ~/.local/bin
mkdir -p "$BIN_DIR"
cp "$SCRIPT_DIR/bin/omarchy-launch-webapp-profile" "$BIN_DIR/"
cp "$SCRIPT_DIR/bin/omarchy-webapp-reset-profile" "$BIN_DIR/"
chmod +x "$BIN_DIR/omarchy-launch-webapp-profile"
chmod +x "$BIN_DIR/omarchy-webapp-reset-profile"
echo "✓ Installed binaries to $BIN_DIR"

# 2. Register/install Quickshell plugin
if command -v omarchy &>/dev/null; then
  echo "✓ Registering Quickshell overlay plugin..."
  omarchy plugin add "$SCRIPT_DIR" --enable --yes || true
fi

# 3. Patch existing web app .desktop files
patched=0
skipped=0

if [[ -d "$APPS_DIR" ]]; then
  while IFS= read -r file; do
    if grep -q "Exec=omarchy-launch-webapp-profile" "$file"; then
      skipped=$((skipped + 1))
      continue
    fi
    app_name=$(grep "^Name=" "$file" | head -1 | cut -d= -f2-)
    sed -i 's|Exec=omarchy-launch-webapp |Exec=omarchy-launch-webapp-profile |' "$file"
    echo "  ✓ Patched desktop entry: ${app_name:-$(basename "$file")}"
    patched=$((patched + 1))
  done < <(grep -rl "Exec=omarchy-launch-webapp " "$APPS_DIR/" 2>/dev/null || true)
fi

echo ""
echo "✓ Setup complete! Patched $patched web app(s), skipped $skipped already patched."
echo -e "\e[32mWhen you launch any web app without a saved profile, the native Quickshell modal will appear.\e[0m"
