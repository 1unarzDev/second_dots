local scheme = require("scheme.current")

local vars = {
    ------------------
    ---- HYPRLAND ----
    ------------------

    -- Misc
    cursorTheme                = "Bibata-Modern-Ice",
    cursorSize                 = 24,

    ------------------
    ---- KEYBINDS ----
    ------------------

    -- Workspaces
    kbMoveWinToWs              = "SUPER + SHIFT",
    -- Upstream puts this on Super+Shift too, so both actions ran on each press
    kbMoveWinToWsSilent        = {},
    kbMoveWinToWsGroup         = "CTRL + SUPER + SHIFT",
    kbGoToWs                   = "SUPER",
    kbGoToWsGroup              = "CTRL + SUPER",
    kbNextWs                   = "SUPER + Right",
    kbPrevWs                   = "SUPER + Left",
    kbMoveWinToWsNext          = { "CTRL + SUPER + Right", "CTRL + SUPER + SHIFT + Right" },
    kbMoveWinToWsPrev          = { "CTRL + SUPER + Left", "CTRL + SUPER + SHIFT + Left" },

    -- Window Group
    kbWindowGroupCycleNext     = "CTRL + ALT + TAB",
    kbWindowGroupCyclePrev     = "CTRL + SHIFT + ALT + TAB",
    kbUngroup                  = "SUPER + SHIFT + G",
    kbToggleGroup              = "SUPER + G",

    -- Window Action
    -- Upstream already registers Super+mouse dragging and resizing.
    kbMoveWindow               = {},
    kbResizeWindow             = {},
    kbWindowPip                = "SUPER + ALT + backslash",
    kbPinWindow                = "SUPER + P",
    kbWindowFullscreen         = "SUPER + SHIFT + F",
    kbWindowBorderedFullscreen = "ALT + F",
    kbToggleWindowFloating     = "ALT + SHIFT + F",
    kbCloseWindow              = "SUPER + C",

    -- Special workspaces toggles
    kbSpecialWs                = "SUPER + U",
    kbSystemMonitorWs          = "CTRL + SHIFT + Escape",
    kbMusicWs                  = "SUPER + S",
    kbCommunicationWs          = "SUPER + T",
    kbTodoWs                   = "SUPER + R",

    -- Apps
    kbTerminal                 = "SUPER + Q",
    kbBrowser                  = "SUPER + B",
    kbEditor                   = "SUPER + E",
    kbFileExplorer             = "SUPER + F",

    -- Misc
    kbSession                  = "SUPER + M",
    kbShowSidebar              = "SUPER + N",
    kbClearNotifs              = "CTRL + ALT + C",
    kbShowPanels               = "ALT + SHIFT + P",
    kbLock                     = "SUPER + Escape",
    kbRestoreLock              = "ALT + SHIFT + L",
    -- Super+Shift+L moves windows; suspend through the session menu.
    kbSleep                    = {},
}

-- From CLI 2.0 on, default apps come from config.json next to this file, and
-- setting them here raises a warning at every login. Older versions only read
-- them from here. Drop this block once every machine runs CLI 2.0.
local upstream = io.open((os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr/variables.lua")
local text = upstream and upstream:read("*a") or ""
if upstream then upstream:close() end
if not text:find("caelestia app", 1, true) then
    vars.terminal      = "foot"
    vars.browser       = "zen-browser"
    vars.editor        = "code"
    vars.fileExplorer  = "foot fish -C yazi"
    vars.audioSettings = "pavucontrol"
end

return vars
