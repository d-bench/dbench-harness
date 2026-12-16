#!/usr/bin/env python3
"""CI check: OceanBase node.env DBENCH_ROOTS must be shell-sourceable (quoted).

Regression: unquoted DBENCH_ROOTS=a;b;c makes `source node.env` execute host:port as a
command → inject exit 127.
"""

from __future__ import annotations

import importlib.util
import subprocess
import sys
import tempfile
from pathlib import Path


def load_generator():
    root = Path(__file__).resolve().parents[2]
    path = root / ".cursor" / "skills" / "dbench-harness-generate-config" / "scripts" / "generate_experiment.py"
    if not path.is_file():
        print(f"FAIL: missing generator {path}", file=sys.stderr)
        sys.exit(1)
    spec = importlib.util.spec_from_file_location("generate_experiment", path)
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    # Required for @dataclass on Python 3.10 when loading via importlib.
    sys.modules[spec.name] = mod
    spec.loader.exec_module(mod)
    return mod


def main() -> int:
    gen = load_generator()
    endpoints = [
        ("10.110.105.75", 2881),
        ("10.110.105.76", 2881),
        ("10.110.105.67", 2881),
    ]
    text = gen.oceanbase_node_env(
        host="10.110.105.76",
        port=2881,
        zone="zone2",
        endpoints=endpoints,
        ob_home="/data/fyx/oceanbase",
        ob_user="fengyouxu",
        cluster="my_ob_cluster",
        cluster_id="1784102062",
    )
    if "DBENCH_ROOTS=" not in text:
        print("FAIL: DBENCH_ROOTS missing", file=sys.stderr)
        return 1
    roots_line = next(line for line in text.splitlines() if line.startswith("DBENCH_ROOTS="))
    # Must quote because value contains ';'
    if ";" in roots_line and not (
        roots_line.startswith("DBENCH_ROOTS='") or roots_line.startswith('DBENCH_ROOTS="')
    ):
        print(f"FAIL: DBENCH_ROOTS not quoted: {roots_line}", file=sys.stderr)
        return 1

    with tempfile.TemporaryDirectory() as tmp:
        env_path = Path(tmp) / "node.env"
        env_path.write_text(text, encoding="utf-8")
        # bash source must succeed and preserve full ROOTS length
        script = f"""
set -euo pipefail
. {env_path}
test -n "${{DBENCH_ROOTS}}"
test "${{#DBENCH_ROOTS}}" -ge 60
echo OK len=${{#DBENCH_ROOTS}}
"""
        proc = subprocess.run(
            ["bash", "-c", script],
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            print("FAIL: bash source node.env failed", file=sys.stderr)
            print(proc.stdout, file=sys.stderr)
            print(proc.stderr, file=sys.stderr)
            return 1
        print(proc.stdout.strip())

    print("check_ha_node_env_quoting: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
