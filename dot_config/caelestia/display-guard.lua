-- Undo timer for display changes, run by Hyprland rather than the shell.
--
-- The Displays page sends a new layout and its undo in one `hyprctl eval`:
--
--   require("display-guard").preview("<token>", { <new specs> }, { <undo specs> }, 15)
--
-- The timer is armed before the first output changes. Unless the same token is
-- kept in time, the undo is sent, whether or not the shell is still running.
-- Each preview has its own token, so an old timer or a late Keep never touches
-- a newer preview. Previewing again before keeping retains the first undo, so
-- undoing always goes back to the last layout that was kept.
--
-- A config reload also ends a preview: monitor-layout.lua then restores the
-- saved layout. From a TTY, `display-recover` does the same by hand.

local M = {}

local current -- { token, undo, timer, connected }
local ended = {} -- token -> "kept" or "reverted", for a clear late answer

local function connected()
    local names = {}
    for _, m in ipairs(hl.get_monitors({ all = true }) or {}) do names[#names + 1] = m.name end
    table.sort(names)
    return table.concat(names, "\n")
end

-- Disabled outputs last, so there is always one on; mirrors after the output
-- they copy.
function M.ordered(specs)
    local function rank(s)
        if s.disabled then return 3 end
        if s.mirror and s.mirror ~= "none" then return 2 end
        return 1
    end
    local out = {}
    for r = 1, 3 do
        for _, s in ipairs(specs) do
            if rank(s) == r then out[#out + 1] = s end
        end
    end
    return out
end

local function send(specs)
    local failed
    for _, s in ipairs(M.ordered(specs)) do
        local ok, err = pcall(hl.monitor, s)
        if not ok then failed = failed or tostring(err) end
    end
    return failed
end

local function finish(how)
    local p = current
    current = nil
    if p.timer then p.timer:set_enabled(false) end
    ended = { [p.token] = how }
    return p
end

-- Send the undo again for anything that did not land where it should
local function check(undo)
    hl.timer(function()
        if current then return end
        local ok, layout = pcall(require, "monitor-layout")
        if not ok then return end
        local live = {}
        for _, m in ipairs(layout.snapshot(true)) do live[m.name] = m end
        local again = {}
        for _, s in ipairs(undo) do
            local m = live[s.output]
            if m and not (s.mirror and s.mirror ~= "none" and m.is_mirror) and not layout.matches(m, s) then
                again[#again + 1] = s
            end
        end
        send(again)
    end, { timeout = 700, type = "oneshot" })
end

local function undo_now()
    local p = finish("reverted")
    send(p.undo)
    check(p.undo)
end

function M.active() return current ~= nil end

function M.token() return current and current.token or "" end

function M.preview(token, specs, undo, seconds)
    assert(type(token) == "string" and token ~= "", "display-guard: no token")
    assert(type(specs) == "table" and #specs > 0, "display-guard: nothing to change")
    assert(current or (type(undo) == "table" and #undo > 0), "display-guard: no undo")

    -- Some output has to stay on: a named one, or one that is not mentioned
    local named, on = {}, false
    for _, s in ipairs(specs) do
        named[s.output] = true
        if not s.disabled and (s.mirror or "none") == "none" then on = true end
    end
    for _, m in ipairs(hl.get_monitors() or {}) do
        if not named[m.name] and not m.is_mirror then on = true end
    end
    assert(on, "display-guard: no display would stay on")

    local first = current
    if first and first.timer then first.timer:set_enabled(false) end
    local p = {
        token = token,
        undo = first and first.undo or undo,
        connected = first and first.connected or connected(),
    }
    current = p
    p.timer = hl.timer(function()
        if current == p then undo_now() end
    end, { timeout = math.max(1, seconds or 15) * 1000, type = "oneshot" })

    local err = send(specs)
    if err then
        undo_now()
        error("display-guard: " .. err)
    end
end

local function expect(token)
    if current and current.token == token then return end
    error("display-guard: " .. (ended[token] or "unknown"))
end

function M.keep(token)
    expect(token)
    finish("kept")
end

function M.revert(token)
    expect(token)
    undo_now()
end

-- Called when outputs come and go. Turning a display off in a preview also
-- raises that event, and must not end it; plugging or unplugging one does,
-- because the undo was made for another set of displays. Returns true while
-- the preview still stands.
function M.outputs_changed()
    if not current then return false end
    if connected() == current.connected then return true end
    undo_now()
    return false
end

return M
