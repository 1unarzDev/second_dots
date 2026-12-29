-- Nothing can be opened between automatic login and the lock screen.
--
-- The session logs in by itself and the shell needs a few seconds to draw its
-- lock. Until caelestia-startup-lock has seen the lock is up, a submap swallows
-- every key and click, so no shortcut can start a terminal. If the lock never
-- comes it stays shut: Ctrl+Alt+F3 still gives a normal password login, where
-- `startup-gate-open` lets you back in.
--
-- The gate only ever shuts at the start of a session. A file per Hyprland
-- instance marks it as shut, so a config reload meanwhile does not open it, and
-- a reload in a running session does not shut it.

local M = {}

local SUBMAP = "startup-lock"
local pending = ("%s/startup-gate-%s"):format(os.getenv("XDG_RUNTIME_DIR") or "/tmp",
    os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "unknown")

local function is_pending()
    local f = io.open(pending, "r")
    if f then f:close() end
    return f ~= nil
end

function M.shut()
    local f = io.open(pending, "w")
    if f then f:close() end
    hl.dispatch(hl.dsp.submap(SUBMAP))
end

-- Called through hyprctl once the lock is confirmed
function M.open()
    os.remove(pending)
    if hl.get_current_submap() == SUBMAP then hl.dispatch(hl.dsp.submap("reset")) end
end

function M.setup()
    hl.define_submap(SUBMAP, function()
        for _, key in ipairs({ "catchall", "mouse:272", "mouse:273", "mouse:274", "mouse_up", "mouse_down" }) do
            hl.bind(key, hl.dsp.no_op())
        end
    end)
    hl.on("hyprland.start", M.shut)
    if is_pending() then hl.dispatch(hl.dsp.submap(SUBMAP)) end
end

if hl and hl.define_submap then M.setup() end

return M
