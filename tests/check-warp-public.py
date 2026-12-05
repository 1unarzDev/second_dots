#!/usr/bin/env python3
import importlib.machinery
import ipaddress
import json
from pathlib import Path
import unittest
from unittest.mock import patch

root = Path(__file__).resolve().parents[1]
m = importlib.machinery.SourceFileLoader(
    "public", str(root / "dot_local/bin/executable_warp-public-priority")
).load_module()


class Discovery(unittest.TestCase):
    def test_discovers_public_physical_addresses_and_ignores_private_mesh_virtual(self):
        addresses = [
            {"ifname": "ens3", "addr_info": [
                {"family": "inet", "local": "203.0.113.10", "prefixlen": 32, "scope": "global"},
                {"family": "inet6", "local": "2001:db8::1", "prefixlen": 128, "scope": "global"},
            ]},
            {"ifname": "CloudflareWARP", "addr_info": [
                {"family": "inet", "local": "100.96.0.27", "prefixlen": 32, "scope": "global"},
            ]},
            {"ifname": "docker0", "addr_info": [
                {"family": "inet", "local": "8.8.8.8", "prefixlen": 32, "scope": "global"},
            ]},
            {"ifname": "lo", "addr_info": [
                {"family": "inet", "local": "9.9.9.9", "prefixlen": 32, "scope": "global"},
            ]},
            {"ifname": "eth0", "addr_info": [
                {"family": "inet", "local": "192.168.1.10", "prefixlen": 24, "scope": "global"},
                {"family": "inet", "local": "100.96.0.30", "prefixlen": 32, "scope": "global"},
            ]},
        ]
        self.assertEqual(m.public_addresses(addresses, 4), {"203.0.113.10/32": "ens3"})
        self.assertEqual(m.public_addresses(addresses, 6), {})

    def test_source_rules_are_exact_host_prefixes(self):
        self.assertEqual(m._rule_source({"src": "203.0.113.10", "srclen": 32}, 4), "203.0.113.10/32")
        self.assertEqual(m._rule_source({"src": "2001:db8::1", "srclen": 128}, 6), "2001:db8::1/128")


class Reconcile(unittest.TestCase):
    def test_check_requires_a_main_route_for_each_source(self):
        def fake_run(*args):
            if args[1] == "-4":
                if "addr" in args:
                    return json.dumps([{"ifname": "ens3", "addr_info": [
                        {"family": "inet", "local": "203.0.113.10", "scope": "global"}]}])
                if "route" in args:
                    return json.dumps([{"table": "main", "dev": "ens3"}])
                return json.dumps([{"priority": m.PRIORITY, "protocol": str(m.PROTOCOL),
                                     "table": "main", "src": "203.0.113.10", "srclen": 32}])
            if "addr" in args or "route" in args:
                return "[]"
            return "[]"
        with patch.object(m, "run", side_effect=fake_run):
            self.assertTrue(m._reconcile(check=True))

    def test_adds_missing_and_removes_stale_without_changing_default_policy(self):
        def fake_run(*args):
            if args[1] == "-4":
                if "addr" in args:
                    return json.dumps([{"ifname": "ens3", "addr_info": [
                        {"family": "inet", "local": "203.0.113.10", "scope": "global"}]}])
                return json.dumps([{"priority": m.PRIORITY, "protocol": str(m.PROTOCOL),
                                     "table": "main", "src": "198.51.100.2", "srclen": 32}])
            if "addr" in args:
                return "[]"
            return "[]"
        with patch.object(m, "run", side_effect=fake_run), patch.object(m.subprocess, "run") as execute:
            m._reconcile()
            calls = [call.args[0] for call in execute.call_args_list]
            self.assertEqual([call[3] for call in calls], ["add", "del"])
            self.assertIn("203.0.113.10/32", calls[0])
            self.assertIn("198.51.100.2/32", calls[1])
            self.assertTrue(all("default" not in call for call in calls))

    def test_refuses_unrelated_priority_before_mutating_either_family(self):
        def fake_run(*args):
            if "addr" in args:
                return "[]"
            return json.dumps([{"priority": m.PRIORITY, "protocol": "unspec",
                                "table": "65743", "fwmark": "0x100cf"}])
        with patch.object(m, "run", side_effect=fake_run), patch.object(m.subprocess, "run") as execute:
            with self.assertRaises(RuntimeError):
                m._reconcile()
            execute.assert_not_called()

    def test_route_probe_rejects_warp_and_accepts_main_interface(self):
        good = json.dumps([{"table": "main", "dev": "ens3"}])
        bad = json.dumps([{"table": "65743", "dev": "CloudflareWARP"}])
        with patch.object(m, "run", return_value=good):
            self.assertTrue(m._route_probe("-4", "203.0.113.10/32", "ens3"))
        with patch.object(m, "run", return_value=bad):
            self.assertFalse(m._route_probe("-4", "203.0.113.10/32", "ens3"))


if __name__ == "__main__":
    unittest.main()
