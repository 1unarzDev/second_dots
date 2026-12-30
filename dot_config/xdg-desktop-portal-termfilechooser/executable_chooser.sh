#!/bin/sh
# Apps' "open file" dialogs: CX Files, so that files of another computer can be
# chosen too (they are copied here first). Saving and choosing a folder stay
# with Yazi. Called by termfilechooser: MULTIPLE DIRECTORY SAVE PATH OUT DEBUG TERM...
multiple=$1 directory=$2 save=$3 path=$4 out=$5
if [ "$save" = 1 ] || [ "$directory" = 1 ]; then
    exec /usr/share/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh "$@"
fi
[ -d "$path" ] || path=$(dirname -- "$path")
[ -d "$path" ] || path=$HOME
"$HOME/.local/bin/file-manager" --choose "$out" "$path"
[ -s "$out" ] || exit 0
[ "$multiple" = 1 ] || sed -i '2,$d' "$out"
grep -qv '^/' "$out" || exit 0

# NAME:/path is on another computer
umask 077
kept=${XDG_CACHE_HOME:-$HOME/.cache}/chooser
mkdir -p "$kept"
find "$kept" -mindepth 1 -maxdepth 1 -mtime +1 -exec rm -rf {} +
here=$(mktemp -d "$kept/XXXXXX")
notify-send -a Files -e -t 3000 -i folder-download "Copying from another computer" "$(grep -v '^/' "$out" | sed 's|.*/||' | head -n 3 | sed 's/&/\&amp;/g; s/</\&lt;/g')" &
n=0
while IFS= read -r line; do
    case $line in
    /*) printf '%s\n' "$line" ;;
    *)
        n=$((n + 1)) && mkdir "$here/$n" # two may have the same name
        # scp reads the far path as a pattern
        far=${line%%:*}:$(printf '%s' "${line#*:}" | sed 's/[][\\*?]/\\&/g')
        if problem=$(scp -r -q -o BatchMode=yes -- "$far" "$here/$n/" 2>&1 </dev/null); then
            printf '%s\n' "$here/$n/${line##*/}"
        else
            notify-send -a Files -i dialog-error "Not copied: ${line##*/}" "$(printf '%s' "$problem" | tail -n 1 | sed 's/&/\&amp;/g; s/</\&lt;/g')"
        fi ;;
    esac
done <"$out" >"$here/chosen"
cat "$here/chosen" >"$out"
