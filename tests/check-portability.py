"""Verify device-independent setup and configurable network destinations."""
import importlib.machinery
import importlib.util
import ipaddress
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
SOURCE = Path(__file__).resolve().parents[1]


FEATURES = ('lunarzInfra', 'warp', 'personalApps', 'personalRepos', 'autologin', 'agentHarness')
OWNER = {'githubUser': '1unarzDev', **{name: True for name in FEATURES}}
STRANGER = {'githubUser': 'someone-else', **{name: False for name in FEATURES}}
# Owner-specific identifiers that must never reach a stranger's machine.
OWNER_MARKERS = ('lunarz', '1unarzDev', 'caa986c8', 'e098bf8e', 'mesh.lunarz.dev', 'roboboat', 'warp-cli')


def chezmoi(*args, data, hostname='brand-new-device', stdin=None):
    with tempfile.TemporaryDirectory() as home:
        config = Path(home) / 'chezmoi.toml'
        config.write_text('')
        return subprocess.check_output([
            'chezmoi', '--source', str(SOURCE), '--config', str(config),
            '--destination', home, *args,
            '--override-data', json.dumps({**data, 'chezmoi': {'hostname': hostname}}),
        ], input=stdin).decode()


def render(relative, hostname, data=OWNER):
    return chezmoi('execute-template', data=data, hostname=hostname, stdin=(SOURCE / relative).read_bytes())


def helper(name):
    loader = importlib.machinery.SourceFileLoader(name, str(SOURCE / 'dot_local/bin' / ('executable_' + name)))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, loader))
    loader.exec_module(module)
    return module


class PortabilityTests(unittest.TestCase):
    def test_stranger_gets_only_the_desktop(self):
        managed = chezmoi('managed', '--include', 'files,scripts', data=STRANGER).split()
        for private in ('.ssh/config', '.config/mesh-ssh/peers.json', '.config/chezmoi/network.json',
                        '.local/bin/mesh-ssh-enroll', '.local/bin/warp-lan-priority', '.local/bin/claude-auth-sync'):
            self.assertNotIn(private, managed)
        self.assertIn('.config/caelestia/hypr-user.lua', managed)
        self.assertFalse([name for name in managed if '40-clone-repos' in name or '25-sddm' in name
                          or 'warp-' in name or 'mesh-ssh' in name or 'agent-harness' in name])
        for name in [
            '.chezmoiscripts/run_onchange_before_00-install-packages.sh.tmpl',
            '.chezmoiscripts/run_onchange_after_20-enable-services.sh.tmpl',
            '.chezmoiscripts/run_after_35-user-tools.sh.tmpl',
            'dot_config/caelestia/shell.json.tmpl',
        ]:
            with self.subTest(template=name):
                text = render(name, 'brand-new-device', STRANGER)
                for marker in OWNER_MARKERS:
                    self.assertNotIn(marker, text)
        packages = render('.chezmoiscripts/run_onchange_before_00-install-packages.sh.tmpl', 'x', STRANGER)
        self.assertIn('hyprland', packages)
        self.assertNotIn('unityhub', packages)
        self.assertNotIn('cloudflare-warp-bin', packages)
        self.assertNotIn('warp-svc', render('.chezmoiscripts/run_onchange_after_20-enable-services.sh.tmpl', 'x', STRANGER))
        self.assertFalse(json.loads(render('dot_config/caelestia/shell.json.tmpl', 'x', STRANGER))['utilities']['vpn']['enabled'])

    def test_agent_harness_is_opt_in_and_off_on_devices_set_up_before_the_flag(self):
        self.assertIn('.chezmoiscripts/41-agent-harness.sh', chezmoi('managed', '--include', 'scripts', data=OWNER).split())
        older = {key: value for key, value in OWNER.items() if key != 'agentHarness'}
        self.assertNotIn('.chezmoiscripts/41-agent-harness.sh', chezmoi('managed', '--include', 'scripts', data=older).split())

    def test_monitor_layout_and_local_ssh_stay_host_local(self):
        managed = chezmoi('managed', data=OWNER).split()
        self.assertFalse([name for name in managed if 'hypr-monitors' in name or name.startswith('.config/caelestia/monitors')])
        self.assertNotIn('hl.monitor', (SOURCE / 'dot_config/caelestia/hypr-user.lua').read_text())
        self.assertIn('Include ~/.ssh/config.local', render('private_dot_ssh/private_config.tmpl', 'x'))

    def test_setup_renders_identically_on_known_and_new_devices(self):
        for name in [
            '.chezmoiscripts/run_after_35-user-tools.sh.tmpl',
            '.chezmoiscripts/run_after_50-zen-sine.sh.tmpl',
            '.chezmoiscripts/run_after_60-zen-preferences.sh.tmpl',
            '.chezmoiscripts/run_onchange_before_00-install-packages.sh.tmpl',
            'dot_config/caelestia/shell.json.tmpl',
        ]:
            with self.subTest(template=name):
                expected = render(name, 'innovation')
                self.assertEqual(expected, render(name, 'tranquility'))
                self.assertEqual(expected, render(name, 'brand-new-device'))
        desktop = json.loads(render('dot_config/caelestia/shell.json.tmpl', 'brand-new-device'))
        self.assertTrue(desktop['general']['idle']['lockBeforeSleep'])
        self.assertEqual([entry['timeout'] for entry in desktop['general']['idle']['timeouts']], [600, 1200, 1800])

    def test_preferences_repair_all_profiles_without_touching_runtime_prefs(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            root = base / 'config/zen'
            root.mkdir(parents=True)
            profiles = [root / 'release', root / 'unused', base / 'external profile']
            for profile in profiles:
                profile.mkdir()
                (profile / 'user.js').write_text('user_pref("browser.tabs.allow_transparent_browser", true);\n'
                    'user_pref("sine.auto-updates", true);\nuser_pref("unrelated", 17);\n'
                    'user_pref("browser.tabs.allow_transparent_browser", true);\n')
                (profile / 'prefs.js').write_text('// runtime-owned\n')
            (root / 'profiles.ini').write_text(f'[Profile0]\nPath=release\nIsRelative=1\n'
                f'[Profile1]\nPath={profiles[2]}\nIsRelative=0\n')
            script = render('.chezmoiscripts/run_after_60-zen-preferences.sh.tmpl', 'brand-new-device')
            env = os.environ | {'XDG_CONFIG_HOME': str(base / 'config')}
            for _ in range(2):
                subprocess.run(['bash'], input=script, text=True, env=env, capture_output=True, check=True)
                for profile in profiles:
                    content = (profile / 'user.js').read_text()
                    self.assertEqual(content.count('browser.tabs.allow_transparent_browser'), 1)
                    for name in ['browser.tabs.allow_transparent_browser', 'sine.auto-updates', 'sine.engine.auto-update']:
                        self.assertIn(f'user_pref("{name}", false);', content)
                    self.assertIn('user_pref("unrelated", 17);', content)
                    self.assertEqual((profile / 'prefs.js').read_text(), '// runtime-owned\n')

    def test_network_policy_accepts_arbitrary_private_lans(self):
        policy = helper('cloudflare-network-policy')
        settings = {'tunneledPrivateNetworks': ['10.42.7.0/24', '192.168.88.0/24', 'fd42:88::/64']}
        excluded = [ipaddress.ip_network(item['address']) for item in policy.exclusions(settings)]
        def direct(value):
            address = ipaddress.ip_address(value)
            return any(address.version == net.version and address in net for net in excluded)
        for address in ['10.42.7.5', '192.168.88.2', 'fd42:88::5']:
            self.assertFalse(direct(address), address)
        for address in ['10.42.8.5', '192.168.1.2', 'fd42:89::5', '127.0.0.1']:
            self.assertTrue(direct(address), address)

    def test_rollout_skips_current_device_at_any_position(self):
        setup = helper('warp-network-setup')
        settings = {'rolloutHosts': ['desktop', 'user@laptop.example', 'server']}
        with patch.object(setup.socket, 'gethostname', return_value='laptop.example'):
            self.assertEqual(setup.remote_hosts(settings), ['desktop', 'server'])
            self.assertEqual(setup.command_on('user@laptop.example', ['echo', 'a b']), ['echo', 'a b'])
            self.assertEqual(setup.command_on('server', ['echo', 'a b'])[-1], "echo 'a b'")
        with patch.object(setup.socket, 'gethostname', return_value='new-device'):
            self.assertEqual(setup.remote_hosts(settings), settings['rolloutHosts'])

    def test_plan_uses_explicit_config_without_credentials_or_remote_calls(self):
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory) / 'network.json'
            config.write_text(json.dumps({'account': 'test-account', 'policy': 'test-policy',
                'profileName': 'Test profile', 'tunneledPrivateNetworks': ['192.168.88.0/24']}))
            result = subprocess.run([sys.executable, str(SOURCE / 'dot_local/bin/executable_cloudflare-network-policy'),
                '--config', str(config), '--plan'], capture_output=True, text=True, check=True,
                env={k: v for k, v in os.environ.items() if k != 'CLOUDFLARE_API_KEY'})
            self.assertEqual(json.loads(result.stdout)['name'], 'Test profile')

    def test_rollback_restores_recorded_profile_after_configuration_changes(self):
        policy = helper('cloudflare-network-policy')
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            config = root / 'network.json'
            config.write_text(json.dumps({'account': 'new-account', 'policy': 'new-profile'}))
            (root / 'last-policy-before.json').write_text(json.dumps({'name': 'Original', 'exclude': []}))
            (root / 'last-policy-target.json').write_text(json.dumps({'path': 'accounts/original/devices/policy/original'}))
            with patch.object(policy, 'ROOT', root), patch.object(policy, 'api') as api, \
                 patch.object(sys, 'argv', ['policy', '--config', str(config), '--rollback']):
                policy.main()
            self.assertEqual(api.call_args.args[:2], ('accounts/original/devices/policy/original', 'PATCH'))


if __name__ == '__main__':
    unittest.main()
