#!/usr/bin/env python3
import importlib.util
import importlib.machinery
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest
from unittest import mock
sys.dont_write_bytecode=True
loader=importlib.machinery.SourceFileLoader('awake',str(Path(__file__).resolve().parents[1]/'dot_local/bin/executable_caelestia-keep-awake'))
spec=importlib.util.spec_from_loader(loader.name,loader)
m=importlib.util.module_from_spec(spec);loader.exec_module(m)

class Awake(unittest.TestCase):
    def test_enabled_survives_shell_absence_and_ipc_failure(self):
        s=m.AwakeState(True)
        self.assertTrue(s.observe(None,lambda:False,lambda:False))
        self.assertTrue(s.observe(1,lambda:None,lambda:True))
    def test_restart_restores_toggle_before_accepting_state(self):
        s=m.AwakeState();self.assertTrue(s.observe(1,lambda:True,lambda:True))
        restored=[]
        self.assertTrue(s.observe(2,lambda:bool(restored),lambda:restored.append(True) or True))
        self.assertEqual(restored,[True])
    def test_failed_restore_keeps_inhibitor_and_retries(self):
        s=m.AwakeState(True)
        self.assertTrue(s.observe(2,lambda:False,lambda:False))
        self.assertIsNone(s.shell_pid)
        self.assertTrue(s.observe(2,lambda:True,lambda:True))
    def test_explicit_disable_releases_awake_state(self):
        s=m.AwakeState(True);s.shell_pid=2
        self.assertFalse(s.observe(2,lambda:False,lambda:True))
        self.assertFalse(s.observe(None,lambda:True,lambda:True))
    def test_no_compositor_yet_is_waited_for_not_a_crash(self):
        for out in ('\n','','no instances','[]','{}','[{}]'):
            m.call=lambda *a,out=out:SimpleNamespace(returncode=0,stdout=out)
            self.assertIsNone(m.find_compositor(),out)
        m.call=lambda *a:None
        self.assertIsNone(m.find_compositor())
    def test_own_compositor_is_preferred_else_the_first(self):
        m.call=lambda *a:SimpleNamespace(returncode=0,stdout='[{"instance":"a"},{"instance":"b"}]')
        for mine,found in (('b','b'),('gone','a')):
            with mock.patch.dict(m.os.environ,HYPRLAND_INSTANCE_SIGNATURE=mine):
                self.assertEqual(m.find_compositor()['instance'],found)

unittest.main()
