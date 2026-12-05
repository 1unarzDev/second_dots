#!/usr/bin/env python3
import json
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
helper = root / "dot_local/bin/executable_mesh-authorized-keys"
key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPy4k9mE4cBU9jBBFwp+5c/0fddpJpiqZS9OPYoRvxOf"

with tempfile.TemporaryDirectory() as directory:
    home = Path(directory)
    ssh = home / ".ssh"
    ssh.mkdir(mode=0o700)
    authorized = ssh / "authorized_keys"
    preserved = 'command="true" ssh-ed25519 unrelated existing\n'
    authorized.write_text(preserved)
    authorized.chmod(0o600)
    env = dict(os.environ, HOME=str(home))
    payload = json.dumps({"version": 1, "keys": {"innovation": key}})
    for _ in range(2):
        result = subprocess.run([str(helper)], input=payload, text=True, env=env,
                                capture_output=True, timeout=5)
        assert result.returncode == 0, result.stderr
    installed = authorized.read_text()
    assert installed.startswith(preserved)
    assert installed.count("mesh-ssh:innovation") == 1
    before = authorized.read_bytes()
    bad = json.dumps({"version": 1, "keys": {"bad;name": key}})
    result = subprocess.run([str(helper)], input=bad, text=True, env=env,
                            capture_output=True, timeout=5)
    assert result.returncode != 0
    assert authorized.read_bytes() == before
print("mesh SSH key merge, preservation, idempotence and validation passed")
