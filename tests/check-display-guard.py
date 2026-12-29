#!/usr/bin/env python3
"""Check the display undo timer in display-guard.lua against a fake Hyprland."""
from pathlib import Path
import subprocess
import sys
import unittest

sys.dont_write_bytecode = True
MODULE = Path(__file__).resolve().parents[1] / 'dot_config/caelestia/display-guard.lua'

PRELUDE = f'''
local sent, timers, outputs = {{}}, {{}}, {{ "A", "B" }}
hl = {{
    monitor = function(s)
        if s.mode == "broken" then error("bad mode") end
        sent[#sent + 1] = s.output .. ":" .. (s.disabled and "off" or s.mode)
    end,
    get_monitors = function() local o = {{}}; for _, n in ipairs(outputs) do o[#o + 1] = {{ name = n }} end; return o end,
    timer = function(fn, o)
        local t = {{ fn = fn, on = true, ms = o.timeout }}
        function t:set_enabled(v) self.on = v end
        timers[#timers + 1] = t; return t
    end,
}}
package.preload["monitor-layout"] = function() return {{ snapshot = function() return {{}} end, matches = function() return true end }} end
local G = dofile({str(MODULE)!r})
local function fire(i) if timers[i].on then timers[i].fn() end end
local function eq(a, b) if a ~= b then error("expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local function log() local s = table.concat(sent, " "); sent = {{}}; return s end
local function fails(text, fn, ...) local ok, e = pcall(fn, ...); assert(not ok and tostring(e):find(text, 1, true), e) end
local undo = {{ {{ output = "A", mode = "old" }}, {{ output = "B", mode = "old" }} }}
local function new(mode) return {{ {{ output = "B", mode = mode }} }} end
'''


def lua(body):
    r = subprocess.run(['lua5.4', '-'], input=PRELUDE + body + '\nprint("ok")', text=True, capture_output=True)
    if r.returncode or not r.stdout.strip().endswith('ok'):
        raise AssertionError(r.stderr or r.stdout)


class DisplayGuard(unittest.TestCase):
    def test_timeout_undoes_once(self):
        lua('''G.preview("a", new("x"), undo, 15); eq(timers[1].ms, 15000); eq(log(), "B:x")
        fire(1); eq(log(), "A:old B:old"); eq(G.active(), false); fails("reverted", G.keep, "a"); eq(log(), "")''')

    def test_keep_cancels(self):
        lua('''G.preview("a", new("x"), undo, 15); log(); G.keep("a"); fire(1); eq(log(), ""); fails("kept", G.revert, "a")''')

    def test_old_timer_and_token_leave_a_newer_preview_alone(self):
        lua('''G.preview("a", new("x"), undo, 15); G.preview("b", new("y"), { { output = "B", mode = "x" } }, 15); log()
        timers[1].fn(); eq(log(), ""); fails("unknown", G.keep, "a"); eq(G.token(), "b")
        fire(2); eq(log(), "A:old B:old")''')

    def test_a_failing_output_undoes_everything(self):
        lua('''fails("bad mode", G.preview, "a", { { output = "A", mode = "x" }, { output = "B", mode = "broken" } }, undo, 15)
        eq(log(), "A:x A:old B:old"); eq(G.active(), false)''')

    def test_refuses_to_leave_nothing_on(self):
        lua('''fails("no display", G.preview, "a", { { output = "A", disabled = true }, { output = "B", disabled = true } }, undo, 15)
        fails("no undo", G.preview, "a", new("x"), {}, 15); eq(log(), "")''')

    def test_turns_displays_off_last(self):
        lua('''G.preview("a", { { output = "A", disabled = true }, { output = "B", mode = "x" } }, undo, 15); eq(log(), "B:x A:off")''')

    def test_unplugging_ends_the_preview(self):
        lua('''eq(G.outputs_changed(), false); G.preview("a", new("x"), undo, 15); log()
        eq(G.outputs_changed(), true); eq(log(), "")
        outputs = { "A" }; eq(G.outputs_changed(), false); eq(log(), "A:old B:old")''')


if __name__ == '__main__':
    unittest.main()
