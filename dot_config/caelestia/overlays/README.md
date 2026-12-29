# Caelestia shell overlays

`caelestia-overlay` builds `~/.local/share/caelestia-overlay/build-*` from the
pacman-installed shell plus these directories, in name order, and points
`~/.config/quickshell/caelestia` at it. See `caelestia-overlay --help`.

| Overlay | What | Retires |
| --- | --- | --- |
| `keep-awake` | Keep Awake turns the idle timers off directly instead of relying on Hyprland (backport of upstream #2345). | With shell 2.6.0, when `marker` appears |
| `pr1629` | Upstream PR #1629 (Nexus Displays page), pinned by `SOURCE`. Never edit by hand. | When `marker` appears in the stock shell |
| `pr1629-local` | Our fixes on top of it. Mostly new files in `files/` plus a few small hook hunks in the patch. | Never; it keeps applying to whatever provides `requires` |

The persistent parts live outside the shell, so a broken overlay never loses
them:

- `~/.config/caelestia/monitor-layout.lua` applies saved layouts and numbers
  monitors left to right, 10 workspaces each.
- `~/.local/state/caelestia/monitor-profiles.json` holds the layouts. The
  shell writes it on Keep.

## After a caelestia-shell update

1. The `caelestia-overlay.path` unit rebuilds on its own. If an overlay no
   longer applies, it is skipped (the others still load) and you get a
   notification. `caelestia-overlay status` lists what was skipped.
2. If `pr1629` was skipped, run `caelestia-overlay update-patch pr1629` to re-pin
   to the PR head.
3. If `pr1629-local` was skipped, run `caelestia-overlay refresh pr1629-local`.
   It re-fits the hunks with fuzz and rewrites the patch. If that fails, edit the
   few hunks by hand: each one only inserts a component or one call.
4. Copy the rewritten patch back into chezmoi (`chezmoi re-add`) and commit.

To change a hook, build a tree with the overlays before it, copy it, edit the
copy, and run `diff -ruN a b` (see `cmd_refresh` for the exact steps).
