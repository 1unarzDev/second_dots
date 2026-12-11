#!/usr/bin/env sh
# Launch foot for the termfilechooser with a transparent Yazi.
#
# Yazi paints every cell with an explicit background (its theme's "overall"
# colour, generated from the Caelestia scheme). Foot only makes such cells
# transparent with alpha-mode=matching AND a default background equal to that
# colour. ~/.config/foot/foot.ini belongs to Caelestia and is replaced on its
# updates, so nothing transparency depends on is left to it: the theme, alpha,
# alpha-mode, blur and background are all set here.
scheme="$HOME/.local/state/caelestia/scheme.json"
bg=$(jq -r '.colours.surface' "$scheme" 2>/dev/null)
[ -n "$bg" ] && [ "$bg" != null ] || bg=0d0e12

# Follow the terminal's own opacity when foot.ini still sets one
alpha=$(sed -n 's/^[[:space:]]*alpha[[:space:]]*=[[:space:]]*\([0-9.]*\).*/\1/p' \
    "${XDG_CONFIG_HOME:-$HOME/.config}/foot/foot.ini" 2>/dev/null | head -n1)
[ -n "$alpha" ] && [ "$alpha" != 1 ] && [ "$alpha" != 1.0 ] || alpha=0.78

exec foot --app-id=yazi-filechooser -T "terminal filechooser" \
    --override=main.initial-color-theme=dark \
    --override=colors-dark.background="$bg" \
    --override=colors-dark.alpha="$alpha" \
    --override=colors-dark.alpha-mode=matching \
    --override=colors-dark.blur=yes \
    "$@"
