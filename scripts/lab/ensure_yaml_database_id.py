#!/usr/bin/env python3
"""Insert experiment.databaseId into suite YAML files (A1–A8 + a-mock).

Id is inferred from the filename. Existing databaseId is left unchanged if already set.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

ORDER = [
    "cockroachdb",
    "oceanbase",
    "kaiwudb",
    "yugabyte",
    "tdengine",
    "influxdb",
    "postgresql",
    "tidb",
    "iotdb",
    "mysql",
]


def infer_db(name: str) -> str | None:
    n = name.lower()
    for db in ORDER:
        if db in n:
            return db
    return None


def patch_text(text: str, db_id: str) -> str:
    if re.search(r"(?m)^  databaseId:\s*\S+", text):
        return text
    m = re.search(r"(?m)^(  name: [^\n]+\n)", text)
    if not m:
        raise ValueError("no experiment name line")
    return text[: m.end()] + f"  databaseId: {db_id}\n" + text[m.end() :]


def files_for_suites() -> list[Path]:
    out: list[Path] = []
    for rel in (
        "generated/compare/tpcc",
        "generated/compare/sysbench-stress",
        "generated/compare/tsbs-scenarios",
        "generated/compare/a8-ha-1h",
        "generated/compare/a-mock",
    ):
        d = ROOT / rel
        if d.is_dir():
            out.extend(sorted(d.glob("*.yaml")))
    return out


def main() -> int:
    changed = 0
    skipped = 0
    missing = 0
    for path in files_for_suites():
        db = infer_db(path.stem)
        if db is None:
            skipped += 1
            continue
        text = path.read_text(encoding="utf-8")
        if "experiment:" not in text:
            skipped += 1
            continue
        new = patch_text(text, db)
        if new != text:
            path.write_text(new, encoding="utf-8")
            changed += 1
            print(f"patched {path.relative_to(ROOT)} -> {db}")
        else:
            skipped += 1
    print(f"done changed={changed} skipped={skipped} missing_infer={missing}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
