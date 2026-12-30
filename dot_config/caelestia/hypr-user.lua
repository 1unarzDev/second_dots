local vars = require("variables")
local fn   = require("utils.functions")

-- Cursor variables
hl.env("XCURSOR_THEME", vars.cursorTheme)
hl.env("HYPRCURSOR_THEME", vars.cursorTheme)
hl.env("XCURSOR_SIZE", vars.cursorSize)
hl.env("HYPRCURSOR_SIZE", vars.cursorSize)

-- Misc variables
hl.env("EDITOR", "nvim")

--- Certain app dark mode theme 
hl.env("GTK_THEME", "adw-gtk3-dark")

-- Remove upstream arrow movement before registering media controls.
for _, key in ipairs({ "up", "down", "left", "right" }) do
    hl.unbind("SUPER + SHIFT + " .. key)
end

-- Player binds
hl.bind(
    "SUPER + SHIFT + up",
    hl.dsp.exec_cmd(
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l " ..
        (vars.volumeMax / 100) .. " @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%+"
    ),
    { locked = true, repeating = true }
)
hl.bind(
    "SUPER + SHIFT + down",
    hl.dsp.exec_cmd(
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%-"
    ),
    { locked = true, repeating = true }
)
hl.bind("SUPER + SHIFT + right", hl.dsp.global("caelestia:mediaNext"), { locked = true })
hl.bind("SUPER + SHIFT + left", hl.dsp.global("caelestia:mediaPrev"), { locked = true })
hl.bind("SUPER + SHIFT + Space", hl.dsp.global("caelestia:mediaToggle"), { locked = true })

-- Laptop controls
hl.bind("ALT + A", hl.dsp.exec_cmd("qs -c caelestia ipc call idleInhibitor toggle"))
hl.bind(
    "ALT + SHIFT + M",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true }
)
hl.bind("ALT + SHIFT + up", hl.dsp.global("caelestia:brightnessUp"), { locked = true, repeating = true })
hl.bind("ALT + SHIFT + down", hl.dsp.global("caelestia:brightnessDown"), { locked = true, repeating = true })

-- Override upstream arrow focus. Horizontal arrows (kbPrevWs/kbNextWs) cycle
-- workspaces inside the focused monitor's block; see monitor-layout.lua.
for _, direction in ipairs({ "left", "right", "up", "down" }) do
    hl.unbind("SUPER + " .. direction)
    if direction == "up" or direction == "down" then
        hl.bind("SUPER + " .. direction, hl.dsp.focus({ direction = direction }))
    end
end

-- Movement binds
hl.bind("SUPER + H", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + L", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + K", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + J", hl.dsp.focus({ direction = "down" }))
hl.bind("SUPER + SHIFT + H", hl.dsp.window.move({ direction = "left" }))
hl.bind("SUPER + SHIFT + L", hl.dsp.window.move({ direction = "right" }))
hl.bind("SUPER + SHIFT + K", hl.dsp.window.move({ direction = "up" }))
hl.bind("SUPER + SHIFT + J", hl.dsp.window.move({ direction = "down" }))
hl.bind("SUPER + ALT + H", fn.resize_active_window(-10, 0), { repeating = true })
hl.bind("SUPER + ALT + L", fn.resize_active_window(10, 0), { repeating = true })
hl.bind("SUPER + ALT + K", fn.resize_active_window(0, -10), { repeating = true })
hl.bind("SUPER + ALT + J", fn.resize_active_window(0, 10), { repeating = true })

-- Ignore all input after automatic login until the lock below is confirmed.
require("startup-gate")

-- Wake the outputs and lock as soon as shell IPC is ready, without an input event.
hl.on("hyprland.start", function()
    hl.exec_cmd('"$HOME/.local/bin/caelestia-startup-lock"')
end)

-- App workspaces (Super+T/S/O/R), moving windows into them, window finder.
require("app-workspaces")

-- Keep the system sleep inhibitor connected to the shell's Keep Awake toggle.
hl.on("hyprland.start", function()
    hl.exec_cmd("systemctl --user start caelestia-keep-awake.service")
end)

-- Clipboard history and phone transfers, in a panel of the shell. When the shell
-- cannot show it (stopped, fullscreen, or updated past the overlay): fuzzel.
local function share(tab, otherwise)
    return hl.dsp.exec_cmd('test "$(qs -c caelestia ipc call share toggle ' .. tab .. ' 2>/dev/null)" = ok || pkill fuzzel || ' .. otherwise)
end
local drop = '"$HOME/.local/bin/drop" '
hl.unbind(vars.kbClipboard)
hl.unbind(vars.kbClipboardDel)
hl.bind(vars.kbClipboard, share("clipboard", "caelestia clipboard pick"))
hl.bind(vars.kbClipboardDel, share("clipboard", "caelestia clipboard delete"))
hl.bind("SUPER + X", share("phone", drop .. "list"))
hl.bind("SUPER + ALT + X", hl.dsp.exec_cmd(drop)) -- the clipboard, at once
hl.bind("SUPER + SHIFT + X", hl.dsp.exec_cmd(drop .. "shot"))
hl.bind("SUPER + SHIFT + V", hl.dsp.exec_cmd(drop .. "last"))
hl.on("hyprland.start", function()
    hl.exec_cmd("systemctl --user start drop.service")
    hl.exec_cmd("systemctl --user start airpods-battery.service")
end)

-- The menu of the shell (overlay space-menu), and its audio page at once. The
-- shell's own shortcuts: a letter typed right after must not go to the window.
hl.bind("SUPER + Space", hl.dsp.global("caelestia:menu"), { description = "Menu" })
hl.bind("SUPER + A", hl.dsp.global("caelestia:menuAudio"), { description = "Audio" })

-- Optional per-host fallback rules in an unmanaged hypr-monitors.lua next to
-- this file. Layouts kept from the Displays page override it.
local monitors = os.getenv("HOME") .. "/.config/caelestia/hypr-monitors.lua"
local handle = io.open(monitors, "r")
if handle then
    handle:close()
    require("hypr-monitors")
end

-- Saved monitor layouts, and ten workspaces per monitor numbered left to right.
require("monitor-layout")
