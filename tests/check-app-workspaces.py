#!/usr/bin/env python3
"""Check the app-workspace keys and window finder with a fake Hyprland API."""
import importlib.machinery
import importlib.util
from pathlib import Path
import subprocess
import sys
import unittest

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / 'dot_config/caelestia/app-workspaces.lua'
FINDER = ROOT / 'dot_local/bin/executable_window-find'

PRELUDE = f'''
local log, open, running, timers, active = {{}}, nil, false, {{}}, nil
local function dsp(name) return function(a) return {{ name = name, arg = a }} end end
hl = {{ get_active_special_workspace = function() return open and {{ name = open }} end,
    get_active_window = function() return active end,
    get_active_workspace = function() return {{ id = 3, name = "3" }} end,
    exec_cmd = function(c) log[#log + 1] = "toast " .. c:match("toaster (%w+)") end,
    timer = function(cb) local t = {{ cb = cb, on = true }}
        function t:set_enabled(v) self.on = v end; timers[#timers + 1] = t; return t end,
    dispatch = function(d)
        if d.name == "toggle" then open = nil elseif d.name == "focus" then open = d.arg.workspace
        elseif d.name == "exec" then log[#log + 1] = "launch" elseif d.name == "move" then log[#log + 1] = "move " .. d.arg.workspace end
    end,
    dsp = {{ exec_cmd = dsp("exec"), focus = dsp("focus"), window = {{ move = dsp("move") }}, workspace = {{ toggle_special = dsp("toggle") }} }} }}
package.loaded["utils.functions"] = {{ toggle = function(n) return function()
    hl.dispatch(hl.dsp.focus({{ workspace = "special:" .. n }}))
    if not running then hl.dispatch(hl.dsp.exec_cmd("app")) end end end }}
local M = dofile({str(MODULE)!r})
local press = M.toggle("communication")
local function eq(a, b) if a ~= b then error("expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
'''


def lua(body):
    result = subprocess.run(['lua5.4', '-'], input=PRELUDE + body + '\nprint("ok")', text=True, capture_output=True)
    if result.returncode or not result.stdout.strip().endswith('ok'):
        raise AssertionError(result.stderr or result.stdout)


class AppWorkspaces(unittest.TestCase):
    def test_pressing_while_starting_never_launches_twice(self):
        lua('''press(); eq(open, "special:communication"); press(); eq(open, nil); press(); eq(open, "special:communication")
        eq(table.concat(log, ","), "launch,toast info")''')

    def test_failed_launch_reports_and_can_retry(self):
        lua('''press(); timers[1].cb(); press(); press()
        eq(table.concat(log, ","), "launch,toast info,toast warn,launch,toast info")''')

    def test_running_app_only_shows_and_hides(self):
        lua('''running = true; press(); press(); eq(open, nil); eq(#log, 0); eq(#timers, 0)''')

    def test_exec_cmd_is_restored_when_upstream_fails(self):
        lua('''local before = hl.dsp.exec_cmd; hl.dispatch = function() error("x") end
        eq(pcall(press), false); eq(hl.dsp.exec_cmd, before)''')

    def test_move_goes_in_and_back_out(self):
        lua('''M.move("music")(); eq(#log, 0)
        active = { workspace = { name = "3" } }; M.move("music")()
        active = { workspace = { name = "special:music" } }; M.move("music")()
        eq(table.concat(log, ","), "move special:music,move 3")''')


class Finder(unittest.TestCase):
    def test_order_and_focused_window(self):
        loader = importlib.machinery.SourceFileLoader('finder', str(FINDER))
        m = importlib.util.module_from_spec(importlib.util.spec_from_loader('finder', loader))
        loader.exec_module(m)

        def win(address, order, title='t'):
            return {'address': address, 'focusHistoryID': order, 'title': title, 'class': 'c', 'workspace': {'name': 'special:music'}}
        rows = m.entries([win('a', 2), win('b', 0), win('c', 1, 'x\ny')], 'b')
        self.assertEqual([address for address, _ in rows], ['c', 'a'])
        self.assertTrue(rows[0][1].startswith('x y  ·  c  ·  music'))
        # Empty workspace: nothing focused, so the latest window is offered too
        self.assertEqual(len(m.entries([win('b', 0)], None)), 1)


if __name__ == '__main__':
    unittest.main()
