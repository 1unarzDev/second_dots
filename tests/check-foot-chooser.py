#!/usr/bin/env python3
"""The termfilechooser Yazi stays transparent whatever Caelestia's foot.ini says."""
from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
SCRIPT = Path(__file__).resolve().parents[1] / 'dot_config/xdg-desktop-portal-termfilechooser/executable_foot-chooser.sh'


def launch(foot_ini):
    """Run the launcher with a stub `foot` that prints its arguments."""
    with tempfile.TemporaryDirectory() as home:
        home = Path(home)
        (home / '.local/state/caelestia').mkdir(parents=True)
        (home / '.local/state/caelestia/scheme.json').write_text(json.dumps({'colours': {'surface': '110d10'}}))
        if foot_ini is not None:
            (home / '.config/foot').mkdir(parents=True)
            (home / '.config/foot/foot.ini').write_text(foot_ini)
        (home / 'bin').mkdir()
        (home / 'bin/foot').write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n')
        (home / 'bin/foot').chmod(0o755)
        env = {'HOME': str(home), 'PATH': f"{home / 'bin'}:{os.environ['PATH']}"}
        out = subprocess.run(['sh', str(SCRIPT), 'yazi', '/tmp'], env=env, capture_output=True, text=True, check=True)
        return out.stdout.splitlines()


class FootChooser(unittest.TestCase):
    def assert_transparent(self, args, alpha):
        for wanted in ('--app-id=yazi-filechooser', '--override=main.initial-color-theme=dark',
                       '--override=colors-dark.background=110d10', f'--override=colors-dark.alpha={alpha}',
                       '--override=colors-dark.alpha-mode=matching'):
            self.assertIn(wanted, args)
        self.assertEqual(args[-2:], ['yazi', '/tmp'])

    def test_caelestia_foot_ini_without_alpha(self):
        self.assert_transparent(launch('[main]\nshell=fish\n[colors-dark]\n'), '0.78')

    def test_no_foot_ini(self):
        self.assert_transparent(launch(None), '0.78')

    def test_follows_terminal_opacity(self):
        self.assert_transparent(launch('[colors-dark]\nalpha=0.6\nalpha-mode=default\n'), '0.6')

    def test_opaque_terminal_does_not_make_chooser_opaque(self):
        self.assert_transparent(launch('[colors-dark]\nalpha=1.0\n'), '0.78')


if __name__ == '__main__':
    unittest.main()
