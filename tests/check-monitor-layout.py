#!/usr/bin/env python3
"""Check saved-layout matching, monitor ordering and workspace blocks in monitor-layout.lua."""
from pathlib import Path
import subprocess
import sys
import unittest

sys.dont_write_bytecode = True
MODULE = Path(__file__).resolve().parents[1] / 'dot_config/caelestia/monitor-layout.lua'

PRELUDE = f'''
local M = dofile({str(MODULE)!r})
local function eq(a, b, what)
    if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end
local function mon(name, desc, x, y, extra)
    local m = {{ name = name, description = desc, x = x, y = y, width = 1920, height = 1080,
        refresh_rate = 60, scale = 1, transform = 0, enabled = true, is_mirror = false }}
    for k, v in pairs(extra or {{}}) do m[k] = v end
    return m
end
'''


def lua(body):
    result = subprocess.run(['lua5.4', '-'], input=PRELUDE + body + '\nprint("ok")', text=True,
                            capture_output=True)
    if result.returncode != 0 or not result.stdout.strip().endswith('ok'):
        raise AssertionError(result.stderr or result.stdout)


class MonitorLayout(unittest.TestCase):
    def test_key_survives_connector_rename(self):
        lua('''
        local a = M.topology_key(M.ids({ mon("DP-2", "Dell A 1", 0, 0), mon("HDMI-A-1", "Dell B 2", 1920, 0) }))
        local b = M.topology_key(M.ids({ mon("HDMI-A-2", "Dell A 1", 0, 0), mon("HDMI-A-1", "Dell B 2", 1920, 0) }))
        eq(a, b, "key")
        ''')

    def test_identical_panels_fall_back_to_connector(self):
        lua('''
        local ids = M.ids({ mon("DP-1", "Same", 0, 0), mon("DP-2", "Same", 1920, 0), mon("eDP-1", "Laptop", 0, 1080) })
        eq(ids["DP-1"], "Same@DP-1"); eq(ids["DP-2"], "Same@DP-2"); eq(ids["eDP-1"], "Laptop")
        eq(M.output_for(ids["DP-1"], "DP-1"), "DP-1")
        eq(M.output_for(ids["eDP-1"], "eDP-1"), "desc:Laptop")
        ''')

    def test_exact_profile_restores_everything(self):
        lua('''
        local db = { profiles = { ["A\\nB"] = { updated = 5, monitors = {
            { id = "A", mode = "1920x1080@144.000", position = "0x0", scale = 1, transform = 0, mirror = "" },
            { id = "B", mode = "1920x1080@60.000", position = "1920x-420", scale = 1, transform = 3, mirror = "" } } } } }
        local live = { mon("HDMI-A-2", "A", 500, 0), mon("HDMI-A-1", "B", 0, 0) }
        local specs = M.plan(db, live)
        eq(#specs, 2, "both differ from live")
        eq(specs[1].output, "desc:A"); eq(specs[1].mode, "1920x1080@144.000"); eq(specs[1].position, "0x0")
        eq(specs[2].transform, 3); eq(specs[2].position, "1920x-420"); eq(specs[2].mirror, "none")
        ''')

    def test_matching_live_state_sends_nothing(self):
        lua('''
        local db = { profiles = { ["A"] = { updated = 1, monitors = {
            { id = "A", mode = "1920x1080@60.000", position = "0x0", scale = 1, transform = 0 } } } } }
        eq(#M.plan(db, { mon("DP-1", "A", 0, 0) }), 0)
        ''')

    def test_reload_sends_even_what_already_matches(self):
        # A reload drops the rules; skipping them flipped the layout every other time
        lua('''
        local db = { profiles = { A = { updated = 1, monitors = {
            { id = "A", mode = "1920x1080@60.000", position = "0x0", scale = 1, transform = 0 } } } } }
        eq(#M.plan(db, { mon("DP-1", "A", 0, 0) }), 0)
        eq(#M.plan(db, { mon("DP-1", "A", 0, 0) }, true), 1)
        ''')

    def test_partial_match_keeps_mode_but_not_position(self):
        lua('''
        local db = { profiles = {
            old = { updated = 1, monitors = { { id = "A", mode = "1280x720@60", position = "0x0", scale = 1, transform = 0 } } },
            new = { updated = 9, monitors = { { id = "A", mode = "2560x1440@165", position = "999x0", scale = 1.25, transform = 1 },
                                              { id = "Z", mode = "1920x1080@60", position = "0x0" } } } } }
        local specs = M.plan(db, { mon("DP-1", "A", 0, 0), mon("DP-2", "Unknown", 1920, 0) })
        eq(#specs, 1, "unknown monitor is left to the defaults")
        eq(specs[1].mode, "2560x1440@165"); eq(specs[1].scale, 1.25); eq(specs[1].position, "auto")
        ''')

    def test_mirror_resolves_to_current_connector_and_goes_last(self):
        lua('''
        local db = { profiles = { ["A\\nB"] = { updated = 1, monitors = {
            { id = "B", mode = "1920x1080@60", position = "0x0", mirror = "A" },
            { id = "A", mode = "1920x1080@60", position = "100x0", mirror = "" } } } } }
        local specs = M.plan(db, { mon("HDMI-A-1", "B", 0, 0), mon("DP-3", "A", 0, 0) })
        eq(specs[#specs].output, "desc:B"); eq(specs[#specs].mirror, "DP-3")
        ''')

    def test_profile_turning_everything_off_is_ignored(self):
        lua('''
        local db = { profiles = { ["A"] = { updated = 1, monitors = { { id = "A", disabled = true } } } } }
        eq(#M.plan(db, { mon("DP-1", "A", 0, 0) }), 0)
        ''')

    def test_order_left_to_right_skips_mirrors_and_disabled(self):
        lua('''
        local o = M.order({
            mon("R", "r", 1920, 0), mon("PORTRAIT", "p", 3840, -420, { transform = 1 }),
            mon("L", "l", -1080, 200), mon("MIR", "m", 0, 0, { is_mirror = true }),
            mon("OFF", "o", -5000, 0, { enabled = false }), mon("TOP", "t", 1920, -1080) })
        local names = {}
        for i, m in ipairs(o) do names[i] = m.name end
        eq(table.concat(names, ","), "L,TOP,R,PORTRAIT")
        ''')

    def test_blocks_and_wrapping(self):
        lua('''
        eq(M.cycle(10, 1), 1); eq(M.cycle(1, -1), 10); eq(M.cycle(11, -1), 20); eq(M.cycle(15, 1), 16)
        eq(M.owner(1, 2), 1); eq(M.owner(10, 2), 1); eq(M.owner(11, 2), 2); eq(M.owner(21, 2), nil)
        eq(M.owner(-98, 2), nil)
        ''')

    def test_flatten_accepts_upstream_bind_shapes(self):
        lua('''
        eq(#M.flatten({ "SUPER + Right", { "A", "" }, nil }), 2); eq(#M.flatten("SUPER + Left"), 1); eq(#M.flatten({}), 0)
        ''')


if __name__ == '__main__':
    unittest.main()
