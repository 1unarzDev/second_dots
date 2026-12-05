#!/usr/bin/env python3
import importlib.machinery
import sys
sys.dont_write_bytecode = True
import json
import ipaddress
from pathlib import Path
import unittest
from unittest.mock import patch

root = Path(__file__).resolve().parents[1]
m = importlib.machinery.SourceFileLoader('lan', str(root/'dot_local/bin/executable_warp-lan-priority')).load_module()

class Routes(unittest.TestCase):
    def test_lan_precedes_warp_and_migrates_only_owned_rules(self):
        routes = {'-4': [dict(dst='192.168.1.0/24',dev='wlan0',protocol='kernel')],
                  '-6': [dict(dst='fe80::/64',dev='wlan0',protocol='kernel')]}
        rules = {family: [dict(priority=10499,table=65743),
                          dict(priority=10500,protocol='242',table='main',dst=route[0]['dst']),
                          dict(priority=10501,protocol='static',table='main',dst='all')]
                 for family, route in routes.items()}
        def run(*args):
            return json.dumps(routes[args[1]] if 'route' in args else rules[args[1]])
        def execute(args, **kwargs):
            family, action = args[1], args[3]
            rule = dict(priority=int(args[5]),dst=args[7],table=args[9],protocol=args[11])
            if action == 'add': rules[family].append(rule)
            else: rules[family].remove(rule)
        with patch.object(m,'run',side_effect=run),patch.object(m.subprocess,'run',side_effect=execute):
            m._reconcile()
            for family, address in [('-4','192.168.1.254'),('-6','fe80::1')]:
                matched = [r for r in rules[family]
                           if r.get('dst','all') == 'all'
                           or ipaddress.ip_address(address) in ipaddress.ip_network(r['dst'])]
                first = min(matched,key=lambda r:r['priority'])
                self.assertEqual(first['table'],'main', f'{family} LAN still uses WARP')
                self.assertTrue(any(r['priority']==10501 and r.get('protocol')=='static'
                                    for r in rules[family]))
                self.assertFalse(any(r['priority']==10500 and r.get('protocol')=='242'
                                     for r in rules[family]))
            self.assertTrue(m._reconcile(check=True))
    def test_ipv6_ra_onlink_prefix_is_local_but_gateway_routes_are_not(self):
        routes = [dict(dst='2001:db8:1::/64',dev='wlan0',protocol='ra'),
                  dict(dst='2001:db8:2::/60',dev='wlan0',protocol='ra',gateway='fe80::1'),
                  dict(dst='default',dev='wlan0',protocol='ra',gateway='fe80::1'),
                  dict(dst='2606:4700:cf1:1000::/64',dev='wlan0',protocol='ra')]
        self.assertEqual(m.connected(routes), {'2001:db8:1::/64'})
    def test_local_priority_does_not_bypass_mesh_or_internet(self):
        routes = [dict(dst='192.168.1.0/24',dev='eth0',protocol='kernel'),
                  dict(dst='10.42.0.0/24',dev='robot',protocol='kernel'),
                  dict(dst='default',dev='eth0',protocol='dhcp'),
                  dict(dst='100.96.0.0/12',dev='CloudflareWARP',protocol='kernel'),
                  dict(dst='100.96.0.0/12',dev='robot',protocol='kernel'),
                  dict(dst='172.17.0.0/16',dev='docker0',protocol='kernel',flags=['linkdown'])]
        self.assertEqual(m.connected(routes), {'192.168.1.0/24','10.42.0.0/24'})
    def test_interface_changes_remove_old_rules(self):
        def run(*args):
            if args[1] == '-6': return '[]'
            if 'route' in args: return json.dumps([dict(dst='10.42.0.0/24',dev='robot',protocol='kernel')])
            return json.dumps([dict(dst='192.168.0.0/24',priority=m.PRIORITY,protocol=m.PROTOCOL,table='main')])
        with patch.object(m,'run',side_effect=run),patch.object(m.subprocess,'run') as execute:
            m._reconcile()
            calls=[c.args[0] for c in execute.call_args_list]
            self.assertEqual([c[3] for c in calls],['add','del'])
            self.assertIn('10.42.0.0/24',calls[0]);self.assertIn('192.168.0.0/24',calls[1])
    def test_iproute_separate_prefix_is_idempotent(self):
        def run(*args):
            v4 = args[1] == '-4'
            if 'route' in args:
                return json.dumps([dict(dst='192.168.0.0/24' if v4 else 'fe80::/64',
                                        dev='eth0',protocol='kernel')])
            return json.dumps([dict(priority=m.PRIORITY,protocol=str(m.PROTOCOL),table='main',
                                    dst='192.168.0.0' if v4 else 'fe80::',dstlen=24 if v4 else 64)])
        with patch.object(m,'run',side_effect=run),patch.object(m.subprocess,'run') as execute:
            self.assertTrue(m._reconcile(check=True))
            m._reconcile()
            execute.assert_not_called()
    def test_refuses_unrelated_priority(self):
        def run(*args):
            return '[]' if 'route' in args else json.dumps([dict(priority=m.PRIORITY,table='main',dst='10.0.0.0/8')])
        with patch.object(m,'run',side_effect=run),patch.object(m.subprocess,'run') as execute:
            with self.assertRaises(RuntimeError):m._reconcile()
            execute.assert_not_called()

class Policy(unittest.TestCase):
    def test_deadlines_allow_documented_propagation_and_validation(self):
        policy = importlib.machinery.SourceFileLoader('timing_policy', str(root/'dot_local/bin/executable_cloudflare-network-policy')).load_module()
        setup = importlib.machinery.SourceFileLoader('timing_setup', str(root/'dot_local/bin/executable_warp-network-setup')).load_module()
        self.assertGreaterEqual(setup.PROPAGATION_SECONDS,600)
        self.assertGreaterEqual(policy.ROLLBACK_SECONDS-setup.PROPAGATION_SECONDS,180)
    def test_exclusions_keep_home_lan_and_mesh_tunneled(self):
        policy = importlib.machinery.SourceFileLoader('policy', str(root/'dot_local/bin/executable_cloudflare-network-policy')).load_module()
        settings = {'tunneledPrivateNetworks': ['192.168.1.0/24', '100.96.0.0/12']}
        networks = [ipaddress.ip_network(n['address']) for n in policy.exclusions(settings)]
        for value, expected in [('192.168.0.1',True),('192.168.1.50',False),
                                ('192.168.255.254',True),('100.64.0.1',True),
                                ('100.96.0.27',False),('100.112.0.1',True),
                                ('1.1.1.1',False),('2606:4700:cf1:1000::c',False),
                                ('fd00::1',True),('198.41.192.167',True)]:
            ip=ipaddress.ip_address(value)
            self.assertEqual(any(ip.version==n.version and ip in n for n in networks),expected,value)

unittest.main()
