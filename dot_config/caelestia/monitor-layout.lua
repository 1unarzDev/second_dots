-- Monitor layout and workspace blocks, owned by these dotfiles (not upstream).
--
-- 1. Saved layouts. The Displays page in the shell writes
--    ~/.local/state/caelestia/monitor-profiles.json when a change is kept:
--
--      { "version": 1, "profiles": { "<key>": { "updated": <unix>, "monitors": [
--          { "id": "<desc>", "disabled": false, "mirror": "<id or empty>",
--            "mode": "1920x1080@60.000", "position": "0x0", "scale": 1, "transform": 0 } ] } } }
--
--    A monitor's id is its description (make, model, serial), so a layout
--    survives moving a cable between DP and HDMI. Two identical panels with no
--    serial would share a description; those fall back to "<desc>@<connector>".
--    The key is every connected id, sorted and joined by newlines. This file
--    only reads it; the shell is the only writer.
--
-- 2. Workspace blocks. Monitors that have a place of their own on the desktop
--    are numbered left to right. Monitor N owns workspaces (N-1)*10+1 to N*10,
--    which is the group of ten the upstream Super+1..0 binds already act on,
--    and what the bar shows with bar.workspaces.shown = 10.
--
-- Everything above `M.setup` is plain Lua so tests can run it without Hyprland.

local M = {}

M.BLOCK = 10

M.state_path = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state"))
    .. "/caelestia/monitor-profiles.json"

-- ── Pure helpers ─────────────────────────────────────────────

-- `mons` are plain tables { name, description }. Returns name -> id.
function M.ids(mons)
    local count = {}
    for _, m in ipairs(mons) do
        local d = m.description or ""
        count[d] = (count[d] or 0) + 1
    end
    local out = {}
    for _, m in ipairs(mons) do
        local d = m.description or ""
        if d == "" or count[d] > 1 then
            out[m.name] = d .. "@" .. m.name
        else
            out[m.name] = d
        end
    end
    return out
end

-- The hl.monitor `output` for an id: by description when it is unique.
function M.output_for(id, name)
    if id:find("@" .. name, 1, true) == #id - #name then
        return name
    end
    return "desc:" .. id
end

function M.topology_key(ids)
    local list = {}
    for _, id in pairs(ids) do list[#list + 1] = id end
    table.sort(list)
    return table.concat(list, "\n")
end

function M.exact_profile(db, key)
    local p = db and db.profiles and db.profiles[key]
    if p and type(p.monitors) == "table" then return p end
    return nil
end

-- The most recently saved entry for one monitor in any profile, so a display
-- seen before keeps its mode, scale and rotation in a new combination.
function M.last_known(db, id)
    local best, best_time = nil, -1
    for _, p in pairs((db and db.profiles) or {}) do
        for _, e in ipairs(p.monitors or {}) do
            if e.id == id and (p.updated or 0) > best_time then
                best, best_time = e, p.updated or 0
            end
        end
    end
    return best
end

-- The newest profile, used at config load before any monitor is known.
function M.latest_profile(db)
    local best, best_time = nil, -1
    for _, p in pairs((db and db.profiles) or {}) do
        if (p.updated or 0) > best_time and type(p.monitors) == "table" then
            best, best_time = p, p.updated or 0
        end
    end
    return best
end

-- hl.monitor spec for a saved entry. `name_of` maps id -> connector for the
-- mirror target, which Hyprland only accepts by name. `exact` is false for a
-- monitor only known from another combination: its position is then unknown.
function M.monitor_spec(entry, output, name_of, exact)
    if entry.disabled then
        return { output = output, disabled = true }
    end
    local spec = {
        output = output,
        disabled = false,
        mode = entry.mode or "preferred",
        position = exact and entry.position or "auto",
        scale = entry.scale or 1,
        transform = entry.transform or 0,
        mirror = "none",
    }
    if exact and entry.mirror and entry.mirror ~= "" then
        local target = name_of and name_of[entry.mirror]
        if target then spec.mirror = target end
    end
    return spec
end

-- Monitors that own a block, left to right then top to bottom. `mons` are
-- plain tables { name, x, y, enabled, is_mirror }.
function M.order(mons)
    local out = {}
    for _, m in ipairs(mons) do
        if m.enabled ~= false and not m.is_mirror then out[#out + 1] = m end
    end
    table.sort(out, function(a, b)
        if a.x ~= b.x then return a.x < b.x end
        if a.y ~= b.y then return a.y < b.y end
        return a.name < b.name
    end)
    return out
end

-- 0-based block of a workspace id
function M.block_of(id)
    return math.floor((id - 1) / M.BLOCK)
end

-- Step within the block of `id`, wrapping 10 -> 1 and 1 -> 10
function M.cycle(id, delta)
    local block = M.block_of(id)
    local slot = (id - 1) % M.BLOCK
    return block * M.BLOCK + (slot + delta) % M.BLOCK + 1
end

-- Workspace id -> index (1-based) of the monitor that should hold it, or nil
-- when there are fewer monitors than blocks.
function M.owner(id, count)
    if type(id) ~= "number" or id < 1 then return nil end
    local idx = M.block_of(id) + 1
    if idx > count then return nil end
    return idx
end

-- Does a live monitor already match a saved spec? Re-sending an identical
-- rule still makes Hyprland modeset, which flickers.
function M.matches(live, spec)
    if spec.disabled then return live.enabled == false end
    if live.enabled == false then return false end
    if spec.mirror ~= "none" then return false end
    if live.is_mirror then return false end
    local w, h, r = tostring(spec.mode):match("^(%d+)x(%d+)@?([%d.]*)")
    if not w then return false end
    if tonumber(w) ~= live.width or tonumber(h) ~= live.height then return false end
    if r ~= "" and math.abs(tonumber(r) - (live.refresh_rate or 0)) > 0.05 then return false end
    if math.abs((tonumber(spec.scale) or 1) - (live.scale or 1)) > 0.001 then return false end
    if (spec.transform or 0) ~= (live.transform or 0) then return false end
    if spec.position ~= "auto" then
        local x, y = tostring(spec.position):match("^(-?%d+)x(-?%d+)$")
        if tonumber(x) ~= live.x or tonumber(y) ~= live.y then return false end
    end
    return true
end

-- Every hl.monitor spec to send for the connected set. Mirrors go last so
-- their target is already in place. `all` includes displays that already look
-- right: a config reload has just dropped their rules, and without new ones
-- Hyprland puts them back to its defaults.
function M.plan(db, live, all)
    local ids = M.ids(live)
    local name_of = {}
    for name, id in pairs(ids) do name_of[id] = name end
    local profile = M.exact_profile(db, M.topology_key(ids))
    local saved = {}
    if profile then
        for _, e in ipairs(profile.monitors) do saved[e.id] = e end
    end

    local specs, mirrors = {}, {}
    for _, m in ipairs(live) do
        local id = ids[m.name]
        local entry = saved[id]
        local exact = entry ~= nil
        entry = entry or M.last_known(db, id)
        if entry then
            local spec = M.monitor_spec(entry, M.output_for(id, m.name), name_of, exact)
            if all or not M.matches(m, spec) then
                if spec.mirror ~= "none" then
                    mirrors[#mirrors + 1] = spec
                else
                    specs[#specs + 1] = spec
                end
            end
        end
    end
    -- Never leave nothing on: a profile that disables every connected display
    -- is ignored.
    local any_on = false
    for _, m in ipairs(live) do
        local e = saved[ids[m.name]]
        if not (e and e.disabled) then any_on = true end
    end
    if not any_on then return {} end
    for _, s in ipairs(mirrors) do specs[#specs + 1] = s end
    return specs
end

-- Binds can be a string or a (nested) list of strings, as in upstream vars.
function M.flatten(keys, out)
    out = out or {}
    if type(keys) == "table" then
        for _, k in pairs(keys) do M.flatten(k, out) end
    elseif type(keys) == "string" and keys:match("%S") then
        out[#out + 1] = keys
    end
    return out
end

-- ── Hyprland side ────────────────────────────────────────────

local function read_db()
    local f = io.open(M.state_path, "r")
    if not f then return { version = 1, profiles = {} } end
    local text = f:read("*a")
    f:close()
    local ok, json = pcall(require, "utils.json")
    if not ok then return { version = 1, profiles = {} } end
    local ok2, db = pcall(json.decode, text)
    if not ok2 or type(db) ~= "table" then return { version = 1, profiles = {} } end
    db.profiles = db.profiles or {}
    return db
end

-- HL.Monitor userdata -> plain table the pure helpers understand
local function snapshot(all)
    local out = {}
    for _, m in ipairs(hl.get_monitors({ all = all }) or {}) do
        out[#out + 1] = {
            name = m.name,
            description = m.description,
            x = m.x,
            y = m.y,
            width = m.width,
            height = m.height,
            refresh_rate = m.refresh_rate,
            scale = m.scale,
            transform = m.transform,
            enabled = m.enabled,
            is_mirror = m.is_mirror,
        }
    end
    return out
end

M.snapshot = snapshot

local function active_id()
    local ws = hl.get_active_workspace()
    if ws and type(ws.id) == "number" and ws.id >= 1 then return ws.id end
    -- Named or special workspace: use the block of the focused monitor
    local mon = hl.get_active_monitor()
    local ordered = M.order(snapshot(false))
    for i, m in ipairs(ordered) do
        if mon and m.name == mon.name then return (i - 1) * M.BLOCK + 1 end
    end
    return 1
end

-- Saved layout for the current set of displays
function M.apply_profile(all)
    local live = snapshot(true)
    if #live == 0 then return end
    for _, spec in ipairs(M.plan(read_db(), live, all)) do
        hl.monitor(spec)
    end
end

-- Rules made by the previous assignment; disabled before new ones are added
local rules = {}

function M.assign_workspaces()
    local ordered = M.order(snapshot(false))
    if #ordered == 0 then return end

    for _, r in ipairs(rules) do pcall(function() r:set_enabled(false) end) end
    rules = {}
    for i, m in ipairs(ordered) do
        for slot = 1, M.BLOCK do
            local first = slot == 1
            rules[#rules + 1] = hl.workspace_rule({
                workspace = tostring((i - 1) * M.BLOCK + slot),
                monitor = m.name,
                default = first,
                persistent = first,
            })
        end
    end

    -- Put workspaces that already exist back on the monitor that owns them,
    -- e.g. after a display was unplugged and plugged back in
    for _, ws in ipairs(hl.get_workspaces() or {}) do
        local idx = not ws.special and M.owner(ws.id, #ordered)
        local target = idx and ordered[idx]
        if target and ws.monitor and ws.monitor.name ~= target.name then
            hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(ws.id), monitor = target.name }))
        end
    end
end

local function bind_keys()
    local vars = require("variables")
    local function rebind(keys, action, opts)
        for _, k in ipairs(M.flatten(keys)) do
            hl.unbind(k)
            hl.bind(k, action, opts)
        end
    end
    local function repeating(key)
        return not key:lower():find("mouse", 1, true) and { repeating = true } or nil
    end
    local function rebind_each(keys, action)
        for _, k in ipairs(M.flatten(keys)) do rebind(k, action, repeating(k)) end
    end

    -- Previous/next workspace stays inside the focused monitor's block
    local function step(delta, move)
        return function()
            local target = tostring(M.cycle(active_id(), delta))
            if move then
                hl.dispatch(hl.dsp.window.move({ workspace = target }))
            else
                hl.dispatch(hl.dsp.focus({ workspace = target }))
            end
        end
    end
    rebind_each(vars.kbNextWs, step(1, false))
    rebind_each(vars.kbPrevWs, step(-1, false))
    rebind_each(vars.kbMoveWinToWsNext, step(1, true))
    rebind_each(vars.kbMoveWinToWsPrev, step(-1, true))

    -- Ctrl+Super+N: go to monitor N; with Shift (or upstream's group-move
    -- modifier) take the window along to that monitor's current workspace
    local function monitor_n(n, move)
        return function()
            local m = M.order(snapshot(false))[n]
            if not m then return end
            if move then
                local live = hl.get_monitor(m.name)
                local ws = live and live.active_workspace
                if ws and ws.id then
                    hl.dispatch(hl.dsp.window.move({ workspace = tostring(ws.id) }))
                end
            else
                hl.dispatch(hl.dsp.focus({ monitor = m.name }))
            end
        end
    end
    for i = 1, 10 do
        local key = i % 10
        if type(vars.kbGoToWsGroup) == "string" then
            rebind(vars.kbGoToWsGroup .. " + " .. key, monitor_n(i, false))
        end
        if type(vars.kbMoveWinToWsGroup) == "string" then
            rebind(vars.kbMoveWinToWsGroup .. " + " .. key, monitor_n(i, true))
        end
    end
end

-- Several events arrive for one hotplug; act once they settle
local pending
local function settle(profile)
    if pending then pending:set_enabled(false) end
    pending = hl.timer(function()
        pending = nil
        -- Turning a display off in a preview raises the same event as
        -- unplugging it; the saved layout must not undo the preview
        local ok, guard = pcall(require, "display-guard")
        local previewing = ok and guard.outputs_changed()
        if profile and not previewing then M.apply_profile() end
        M.assign_workspaces()
    end, { timeout = 300, type = "oneshot" })
end

function M.setup()
    -- Before any output exists (login), register the newest saved layout as
    -- rules so the first modeset is already the right one
    local latest = M.latest_profile(read_db())
    if latest and #(hl.get_monitors() or {}) == 0 then
        for _, e in ipairs(latest.monitors) do
            if not e.disabled and (not e.mirror or e.mirror == "") and not e.id:find("@", 1, true) then
                hl.monitor(M.monitor_spec(e, "desc:" .. e.id, nil, true))
            end
        end
    end

    -- Config reload: outputs already exist
    if #(hl.get_monitors() or {}) > 0 then
        M.apply_profile(true)
        M.assign_workspaces()
    end

    hl.on("hyprland.start", function() settle(true) end)
    hl.on("monitor.added", function() settle(true) end)
    hl.on("monitor.removed", function() settle(true) end)
    -- The shell moved or resized something: only the numbering can change
    hl.on("monitor.layout_changed", function() settle(false) end)

    bind_keys()
end

if hl and hl.get_monitors then
    M.setup()
end

return M
