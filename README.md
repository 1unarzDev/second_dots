# Arch desktop configuration

A chezmoi source for an Arch Linux desktop built on Hyprland and Caelestia. It
works on any device regardless of hostname or username, and anyone can use it:
the owner's network, apps and repositories are opt-in features.

## Install

```sh
chezmoi init --apply https://github.com/1unarzDev/second_dots.git   # fresh install
chezmoi update                                                       # existing checkout
```

Applying needs sudo for packages, services, groups and SDDM. Group changes take
effect after logging out. Package setup runs a full `pacman -Syu`; a package
that fails to install is reported at the end instead of stopping the rest.

`chezmoi init` asks a few questions once and stores the answers in
`~/.config/chezmoi/chezmoi.toml` (re-ask with `chezmoi init --prompt`). Every
feature defaults to off unless the GitHub username is `1unarzDev`:

| Prompt | Data key | Turns on |
| --- | --- | --- |
| GitHub username | `githubUser` | owner defaults for the features below |
| Join the lunarz network | `lunarzInfra` | shared `~/.ssh/config` and mesh-ssh enrollment (need the private network inventory), Claude gateway sync, WARP policy tools |
| Use Cloudflare WARP | `warp` | WARP client and service, LAN/DNS/public priority routing, shell VPN toggle |
| Install extra applications | `personalApps` | `.chezmoidata/application-packages.json`, Rust and DVC |
| Clone personal repositories | `personalRepos` | `.chezmoidata/repos.yaml` |
| Enable SDDM autologin | `autologin` | autologin into Hyprland |
| Install the agent toolkit | `agentHarness` | clones or pulls the private toolkit in `.chezmoidata/harness.yaml` to `~/harness` and runs its `bin/install-links`, which links it into `~/.claude` |

Without prompts (the flag keys are the prompt texts):

```sh
chezmoi init --apply --promptDefaults --promptString 'GitHub username=you' \
  https://github.com/1unarzDev/second_dots.git
```

## Per-host files

These are never managed or removed by chezmoi:

- `~/.local/state/caelestia/monitor-profiles.json`: monitor layouts, saved
  when you press Keep in Nexus → Displays. There is one per set of connected
  displays, matched by make/model/serial rather than port.
  `monitor-layout.lua` restores it at login, on hotplug and on reload.
- `~/.config/caelestia/hypr-monitors.lua`: optional fallback `hl.monitor` rules
  for display sets that have nothing saved yet.
- Workspaces: monitors are numbered left to right and each one owns 10
  (1–10, 11–20, …). Super+1..0 stays on the focused monitor, Super+←/→ wraps
  inside its ten, and Ctrl+Super+N jumps to monitor N.
- `~/.config/caelestia/monitors/`: per-monitor shell overrides.
- `~/.ssh/config.local`: extra SSH hosts, included before the shared ones.

## What it sets up

- Packages from `.chezmoidata/packages.yaml` and
  `.chezmoidata/application-packages.json`; NVIDIA drivers only when NVIDIA
  hardware is present.
- Caelestia, optional SDDM autologin into Hyprland, and a password lock screen
  on startup. Local Caelestia shell patches in `~/.config/caelestia/overlays`
  are applied by `caelestia-overlay` and retire once released upstream. See
  `dot_config/caelestia/overlays/README.md` for what to do after a shell update.
- Zen browser preferences, extensions and Sine mods (`.chezmoidata/zen.yaml`).
  Extensions appear at Zen's next start; their own settings are not copied. Close
  Zen and apply again to finish any deferred Sine setup.
- Yazi plugins and theme, declared Git repositories, and shared developer tools
  (Node/nvm, pnpm, uv, Go, micromamba, Rust, DVC).
- Login: with automatic login, `startup-gate.lua` ignores all input until the
  lock is confirmed. If the lock never comes, log in on a TTY (Ctrl+Alt+F3) and
  run `startup-gate-open`.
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
- Super+T/S/O/R: show or hide the Discord, Spotify, Obsidian and Todoist
  workspaces, starting the app once if needed. Add Ctrl to move the focused
  window in, or back out from inside (`app-workspaces.lua`).
- Super+Tab: previous workspace; Super+W: find an open window; Super+,: settings;
  Super+D: display settings. In settings and in panels opened with a key: arrows,
  Tab or H/J/K/L move, Enter chooses, Space toggles, left/right change a slider,
  Shift+arrows move a display or a list entry, Esc goes back.
- Super+V: clipboard history; Super+X: phone transfers (Tab switches between the
  two). Super+Alt+X: send the clipboard at once; Super+Shift+X: send part of the
  screen; Super+Shift+V: copy the newest text from the phone; Yazi c p: send files. Set up once with `drop setup URL`.
- Pictures open in mpv (`view-pictures`): the arrows go through the folder, q or Esc closes.
- Super+F: files, in CX where it has `cx browse` (`'` and a device's letter show
  another machine), else in Yazi; `file-manager --yazi` always opens Yazi.
- Yazi Ctrl+N: drag selected files; Yazi Ctrl+O: choose an opener.

## Networking (`lunarzInfra` / `warp`)

Network data (SSH hosts, mesh peers, WARP profile IDs) lives in
the private `~/.config/chezmoi/network.json` on each owner device (not in
git; copy it over when setting up a device). Without it the network files are
skipped.

- `warp-lan-priority` and `warp-public-priority` keep LAN and public-service
  traffic off the WARP tunnel. Each takes `--install` (sudo) or `--check`.
- `cloudflare-network-policy` manages the WARP device profiles: `--plan`,
  `--apply` and `--rollback`. Applying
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
