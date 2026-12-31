# Caelestia shell overlays

`caelestia-overlay` builds `~/.local/share/caelestia-overlay/build-*` from the
pacman-installed shell plus these directories, in name order, and points
`~/.config/quickshell/caelestia` at it. See `caelestia-overlay --help`.

| Overlay | What | Retires |
| --- | --- | --- |
| `displays` | Shell 2.7 on: the Displays page, ported from `pr1629` and `pr1629-local`, with its undo held by Hyprland. | When #1629 is released (`marker`) |
| `devices` | The laptop's own backlight when there are two graphics chips; battery percentage in the Bluetooth popout (AirPods: `airpods-battery.service`). | When upstream has its own |
| `nexus-keys` | Shell 2.7 on, on top of `displays`: Nexus, the dashboard, sidebar, utilities and bar popouts can be used from the keyboard. How it works: the comment in `files/components/keynav/KeyNav.qml`. | When upstream has its own |
| `pr1567` | Shell 2.7 on: upstream PR #1567, the lock screen fits a vertical monitor. Ported to the colour names of 2.7. | Delete it when the shell reports it as skipped: then it is released |
| `pr2466` | Shell 2.7 on: upstream PR #2466, stops a crash at startup when icons load twice at once. | Delete it when the shell reports it as skipped: then it is released |
| `space-menu` | Shell 2.7 on: the Super+Space menu (Super+A: its audio page), a third view of the launcher drawer. Needs `share`, and applies after it: its name has to sort behind. | |
| `keep-awake` | Keep Awake turns the idle timers off directly instead of relying on Hyprland (backport of upstream #2345). | With shell 2.6.0, when `marker` appears |
| `pr1629` | Upstream PR #1629 (Nexus Displays page), pinned by `SOURCE`. Never edit by hand. | With shell 2.7 (`marker`), replaced by `displays` |
| `pr1629-local` | Our fixes on top of it. Mostly new files in `files/` plus a few small hook hunks in the patch. | With shell 2.7 (`marker`), replaced by `displays` |

The persistent parts live outside the shell, so a broken overlay never loses
them:

- `~/.config/caelestia/monitor-layout.lua` applies saved layouts and numbers
  monitors left to right, 10 workspaces each.
- `~/.local/state/caelestia/monitor-profiles.json` holds the layouts. The
  shell writes it on Keep.
- `~/.config/caelestia/display-guard.lua` undoes a display change after 15 s
  unless it is kept. It runs in Hyprland, so it works with the shell hung or
  gone. `display-recover` does it by hand, also from a TTY.

## Updating

Use `caelestia update`, not a plain package upgrade: from CLI 2.0 on the
packages and `~/.config/hypr` have to move together, or the shell's own keys and
its start at login call commands that no longer exist.

## After a caelestia-shell update

1. The `caelestia-overlay.path` unit rebuilds on its own. If an overlay no
   longer applies, it is skipped (the others still load) and you get a
   notification. `caelestia-overlay status` lists what was skipped.
2. Before shell 2.7, `displays` and `pr2466` are always skipped.
3. If `displays` was skipped later, run `caelestia-overlay refresh displays`.
   It re-fits the hunks with fuzz and rewrites the patch. If that fails, edit the
   few hunks by hand: each one only inserts a component or one call.
4. Copy the rewritten patch back into chezmoi (`chezmoi re-add`) and commit.

To change a hook, build a tree with the overlays before it, copy it, edit the
copy, and run `diff -ruN a b` (see `cmd_refresh` for the exact steps).
