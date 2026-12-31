#!/usr/bin/env python3
"""Build the Caelestia overlays in a sandbox: all apply, a broken one is skipped alone, `requires` gates."""
from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import unittest.mock

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parents[1]
TOOL = SOURCE / 'dot_local/bin/executable_caelestia-overlay'
OVERLAYS = SOURCE / 'dot_config/caelestia/overlays'
STOCK = Path('/etc/xdg/quickshell/caelestia')
# Shell 2.7 has this file: `displays` and `pr2466` need it, and the pr1629
# overlays that `displays` replaces retire with it
NEW = (STOCK / 'services/InternalIpc.qml').exists()
WAITING = ['displays', 'nexus-keys', 'pr1567', 'pr2466']  # skipped on an older shell


def run(home, fn):
    """Source the tool's functions (not its command dispatch) and call `fn`."""
    functions = TOOL.read_text().split('\ncase ${1:-status} in')[0]
    env = os.environ | {'XDG_CONFIG_HOME': str(home / 'config'), 'XDG_DATA_HOME': str(home / 'data'),
                        'PATH': os.environ['PATH']}
    env.pop('HYPRLAND_INSTANCE_SIGNATURE', None)
    return subprocess.run(['bash', '-c', functions + '\nnotify() { log "$@"; }\n' + fn],
                          env=env, capture_output=True, text=True)


@unittest.skipUnless((STOCK / 'shell.qml').exists(), 'caelestia-shell is not installed')
class Overlay(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp())
        self.overlays = self.home / 'config/caelestia/overlays'
        shutil.copytree(OVERLAYS, self.overlays, ignore=shutil.ignore_patterns('README.md'))

    def tearDown(self):
        shutil.rmtree(self.home)

    def build(self):
        result = run(self.home, 'build')
        self.assertEqual(result.returncode, 0, result.stderr)
        return Path(result.stdout.strip())

    def test_all_overlays_apply_to_installed_shell(self):
        tree = self.build()
        self.assertEqual((tree / '.overlay-skipped').read_text().split(), [] if NEW else WAITING)
        self.assertIn('MonitorProfiles.save', (tree / 'services/Monitors.qml').read_text())
        self.assertIn('ConfirmBar {', (tree / 'modules/nexus/pages/monitors/MonitorDetail.qml').read_text())
        self.assertTrue((tree / 'modules/MonitorConfirm.qml').exists())
        if NEW:
            self.assertIn('KeyNav.take', (tree / 'modules/nexus/pages/monitors/ConfirmBar.qml').read_text())
        stamp = (tree / '.overlay-stamp').read_text()
        for name in ['displays'] if NEW else ['pr1629', 'pr1629-local']:
            self.assertIn(f':{name} ', stamp)

    @unittest.skipIf(NEW, 'the pr1629 overlays are retired')
    def test_broken_overlay_is_skipped_without_the_others(self):
        patch = self.overlays / 'pr1629-local/pr1629-local.patch'
        patch.write_text(patch.read_text().replace('     function keepChanges(): void {', '     function nope(): void {'))
        tree = self.build()
        self.assertEqual((tree / '.overlay-skipped').read_text().split(), ['displays', 'nexus-keys', 'pr1629-local', 'pr2466'])
        self.assertTrue((tree / 'services/Monitors.qml').exists())
        self.assertFalse((tree / 'modules/MonitorConfirm.qml').exists(), 'files/ of a skipped overlay must not leak')

    @unittest.skipIf(NEW, 'the pr1629 overlays are retired')
    def test_requires_skips_overlay_when_dependency_missing(self):
        shutil.rmtree(self.overlays / 'pr1629')
        tree = self.build()
        self.assertEqual((tree / '.overlay-skipped').read_text().split(), ['displays', 'nexus-keys', 'pr1629-local', 'pr2466'])
        self.assertFalse((tree / 'services/MonitorProfiles.qml').exists())
        self.assertIn('Services.IdleInhibitor.enabled', (tree / 'modules/IdleMonitors.qml').read_text(),
                      'an overlay that needs nothing still applies')

    @unittest.skipIf(NEW, 'the pr1629 overlays are retired')
    def test_build_fails_cleanly_when_nothing_applies(self):
        shutil.rmtree(self.overlays / 'pr1629')
        shutil.rmtree(self.overlays / 'keep-awake')
        result = run(self.home, 'build')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('needs services/Monitors.qml', result.stderr)
        self.assertFalse(list((self.home / 'data/caelestia-overlay').glob('build-*')))

    def test_overlays_apply_in_name_order_in_any_locale(self):
        for lang in ('C', 'en_US.UTF-8'):
            env = os.environ | {'LANG': lang, 'LC_ALL': lang, 'LC_COLLATE': lang}
            with unittest.mock.patch.dict(os.environ, env):
                result = run(self.home, 'active_overlays | xargs -n1 basename')
            self.assertEqual(result.stdout.split(), ['devices', 'displays', 'nexus-keys', 'pr1567', 'pr2466', 'share', 'space-menu'] if NEW else
                             ['devices', 'displays', 'keep-awake', 'nexus-keys', 'pr1567', 'pr1629', 'pr1629-local', 'pr2466', 'share', 'space-menu'], lang)

    @unittest.skipIf(NEW, 'the pr1629 overlays are retired')
    def test_stamp_changes_with_files_tree(self):
        before = run(self.home, 'desired_stamp').stdout
        (self.overlays / 'pr1629-local/files/services/DisplayPresets.qml').write_text('// changed\n')
        self.assertNotEqual(before, run(self.home, 'desired_stamp').stdout)

    @unittest.skipIf(NEW, 'the pr1629 overlays are retired')
    def test_refresh_is_a_no_op_when_patch_fits(self):
        patch = self.overlays / 'pr1629-local/pr1629-local.patch'
        before = patch.read_text()
        result = run(self.home, 'is_enabled() { return 1; }; cmd_refresh pr1629-local')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(patch.read_text(), before)


if __name__ == '__main__':
    unittest.main()
