#!/usr/bin/env bash
set -euo pipefail
# Super+S starts Spotify through `spicetify watch -s`, which does not read
# ~/.config/spotify-flags.conf. Give Spicetify the same flags; Spotify uses
# them at its next start. The rest of this file belongs to Spicetify.
config="${XDG_CONFIG_HOME:-$HOME/.config}/spicetify/config-xpui.ini"
flags='--enable-features=UseOzonePlatform|--ozone-platform=wayland'
[[ -f $config ]] || exit 0
current=$(sed -nE 's/^spotify_launch_flags[[:space:]]*=[[:space:]]*(.*)$/\1/p' "$config")
[[ -z $current ]] || exit 0 # already set, by this or by hand
sed -i -E "s/^(spotify_launch_flags[[:space:]]*=).*/\1 $flags/" "$config"
