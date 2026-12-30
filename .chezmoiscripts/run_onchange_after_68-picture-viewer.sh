#!/usr/bin/env bash
set -euo pipefail
# Pictures open in mpv, not in whichever program claims them (Cura does).
# Runs once, so a default chosen later on the device stays.
command -v xdg-mime >/dev/null || exit 0
mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}"
xdg-mime default view-pictures.desktop image/png image/jpeg image/gif image/webp image/avif image/heic image/heif image/bmp image/tiff image/jxl
