#!/usr/bin/env sh
# Launch foot for the termfilechooser with its background matching the current
# Caelestia surface colour, so foot's alpha-mode=matching makes Yazi transparent.
bg=$(jq -r '.colours.surface' "$HOME/.local/state/caelestia/scheme.json" 2>/dev/null)
[ -n "$bg" ] && [ "$bg" != null ] || bg=0d0e12
exec foot --app-id=yazi-filechooser --override=colors-dark.background="$bg" -T "terminal filechooser" "$@"
