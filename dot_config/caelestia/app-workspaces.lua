-- App workspaces (Discord, music, notes, ...) and window keys, owned by these
-- dotfiles (not upstream). Everything here runs inside Hyprland, so it keeps
-- working when the shell is slow or gone.
--
-- Upstream's fn.toggle opens the workspace and starts its app when no window
-- exists yet. While a slow app is still starting there is no window either, so
-- a second press used to start another copy and hide the workspace. M.toggle
-- remembers the launch: until a window opens or LAUNCH_TIMEOUT passes, the key
-- only shows and hides the workspace.

local M = {}

M.LAUNCH_TIMEOUT = 30000 -- ms

M.LABELS = {
    communication = "Discord",
    music = "Spotify",
    notes = "Obsidian",
    todo = "Todoist",
    sysmon = "System monitor",
}

local pending = {} -- workspace name -> timer of a launch without a window yet

local function toast(kind, title, text, icon)
    hl.exec_cmd(("qs -c caelestia ipc call toaster %s '%s' '%s' %s"):format(kind, title, text, icon))
end

local function settle(name)
    if pending[name] then pending[name]:set_enabled(false) end
    pending[name] = nil
end

function M.toggle(name)
    local upstream = require("utils.functions").toggle(name)
    local label = M.LABELS[name] or name

    return function()
        local open = hl.get_active_special_workspace()
        if open and open.name == "special:" .. name then
            return hl.dispatch(hl.dsp.workspace.toggle_special(name))
        end
        if pending[name] then
            return hl.dispatch(hl.dsp.focus({ workspace = "special:" .. name }))
        end

        -- Upstream decides whether anything has to start; note whether it did
        local launched = false
        local exec_cmd = hl.dsp.exec_cmd
        hl.dsp.exec_cmd = function(...)
            launched = true
            return exec_cmd(...)
        end
        local ok, err = pcall(upstream)
        hl.dsp.exec_cmd = exec_cmd
        if not ok then error(err, 0) end

        if launched then
            toast("info", "Starting " .. label, "It opens here when it is ready", "hourglass_top")
            pending[name] = hl.timer(function()
                pending[name] = nil
                toast("warn", label .. " did not open", "Hide and reopen this workspace to try again", "warning")
            end, { timeout = M.LAUNCH_TIMEOUT, type = "oneshot" })
        end
    end
end

-- Send the focused window to an app workspace; from inside it, send it back to
-- the normal workspace underneath.
function M.move(name)
    return function()
        local win = hl.get_active_window()
        if not win then return end
        local target = "special:" .. name
        if win.workspace and win.workspace.name == target then
            local under = hl.get_active_workspace()
            if not under then return end
            target = under.id and tostring(under.id) or under.name
        end
        hl.dispatch(hl.dsp.window.move({ workspace = target }))
    end
end

local function settings_window()
    for _, win in ipairs(hl.get_windows() or {}) do
        if win.initial_title:find("^Nexus") or win.title:find("^Nexus — ") then
            return win
        end
    end
end

-- The shell opens another settings window on every call, so reuse an open one
function M.settings()
    local win = settings_window()
    if win then return hl.dispatch(hl.dsp.focus({ window = win })) end
    hl.dispatch(hl.dsp.global("caelestia:nexus"))
end

-- Its Displays page (overlay nexus-keys), also in a window that is open already
function M.displays()
    local win = settings_window()
    if win then hl.dispatch(hl.dsp.focus({ window = win })) end
    hl.dispatch(hl.dsp.global("caelestia:nexusDisplays"))
end

function M.setup()
    local vars = require("variables")
    local keys = {
        communication = vars.kbCommunicationWs,
        music = vars.kbMusicWs,
        notes = "SUPER + O",
        todo = vars.kbTodoWs,
        sysmon = vars.kbSystemMonitorWs,
    }
    for name, key in pairs(keys) do
        hl.unbind(key)
        hl.bind(key, M.toggle(name), { description = "Show or hide " .. M.LABELS[name] })
    end

    -- Ctrl + the same key moves a window there
    keys.sysmon = nil
    keys.special = vars.kbSpecialWs
    for name, key in pairs(keys) do
        hl.bind("CTRL + " .. key, M.move(name),
            { description = "Move window to or from " .. (M.LABELS[name] or "the spare workspace") })
    end

    hl.bind("SUPER + Tab", hl.dsp.focus({ workspace = "previous" }), { description = "Previous workspace" })
    hl.bind("SUPER + W", hl.dsp.exec_cmd('pkill fuzzel || "$HOME/.local/bin/window-find"'),
        { description = "Find an open window" })
    hl.bind("SUPER + Comma", M.settings, { description = "Settings" })
    hl.bind("SUPER + D", M.displays, { description = "Display settings" })

    hl.on("window.open", function(win)
        local ws = win and win.workspace and win.workspace.name or ""
        settle(ws:match("^special:(.+)$") or "")
    end)
end

if hl and hl.bind then
    M.setup()
end

return M
