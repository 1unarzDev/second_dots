# Arch desktop configuration

A chezmoi source for an Arch Linux desktop built on Hyprland and Caelestia. It
works on any device regardless of hostname or username.

## Install

```sh
chezmoi init --apply https://github.com/1unarzDev/second_dots.git   # fresh install
chezmoi update                                                       # existing checkout
```

Applying needs sudo for packages, services, groups and SDDM. Group changes take
effect after logging out. Package setup runs a full `pacman -Syu`.

## What it sets up

- Packages from `.chezmoidata/packages.yaml` and
  `.chezmoidata/application-packages.json`; NVIDIA drivers only when NVIDIA
  hardware is present.
- Caelestia, SDDM autologin into Hyprland, and a password lock screen on startup.
- Zen browser preferences and Sine mods (`.chezmoidata/zen.yaml`). Close Zen and
  apply again to finish any deferred Sine setup.
- Yazi plugins and theme, declared Git repositories, and shared developer tools
  (Node/nvm, pnpm, uv, Go, micromamba, Rust, DVC).
- Idle handling: lock at 10 minutes, blank at 20, suspend at 30 unless Keep Awake
  is on.

Claude Code and Codex are not installed; their configuration applies once you
install them.

## Private files

These are never committed. Copy them to each device:

- `~/.config/caelestia/.env.secrets`: provider tokens and gateway URLs.
- `~/.config/claude/access.fish`: Cloudflare Access headers for Claude Code.

## Controls

- Super+Shift+Up/Down: volume; Super+Shift+Left/Right: previous/next track.
- Super+Shift+H/J/K/L: move windows; Super+arrows: focus windows.
- Ctrl+Super+Left/Right: switch workspaces.
- Alt+Tab / Alt+Shift+Tab: cycle windows; add Ctrl to cycle groups.
- Super+Escape: lock; Alt+Shift+L: restore the lock shell.
- Alt+F: maximize; Alt+Shift+F: toggle floating; Super+P: pin window.
- Alt+A: toggle Keep Awake.
- Alt+Shift+M: microphone mute; Super+Shift+M: speaker mute.
- Alt+Shift+Up/Down: brightness; Alt+Shift+P: toggle panels.
- Super+O: Obsidian (`special:notes`); Super+T: Vesktop (`special:communication`).
- Yazi Ctrl+N: drag selected files; Yazi Ctrl+O: choose an opener.

## Networking

Network data (SSH hosts, mesh peers, WARP profile IDs) lives in
`.chezmoidata/network.json`.

- `warp-lan-priority` and `warp-public-priority` keep LAN and public-service
  traffic off the WARP tunnel. Each takes `--install` (sudo) or `--check`.
- `cloudflare-network-policy` manages the WARP device profiles: `--plan`,
  `--apply`, `--rollback`, `--apply-direct` and `--remove-direct`. Applying
  needs `CLOUDFLARE_API_KEY` and arms a 15-minute automatic rollback; delete the
  printed pending file to accept.
- `warp-network-setup` rolls the policy out to all configured devices;
  `--check` only validates.
- `mesh-ssh-enroll` shares the device's SSH public key with mesh peers after
  the first trusted login.

## Tests

```sh
python tests/check-setup.py -v
python tests/check-portability.py -v
python tests/check-bindings.py   # inside a running desktop
```

Each file in `tests/` can be run on its own. They use fixtures and never change
the live system.
