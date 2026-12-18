#!/usr/bin/env python3
"""Sample statements.json for public upload — run on the lab host.

Does **not** fingerprint-aggregate or rewrite the original. Streams the large
sidecar and writes a small Top-N-by-latency sample (default 200 rows) suitable
for public/reports and upload gates.

Typical remote use:
  python3 sample_statements.py /path/statements.json -o /tmp/statements.sample.json
  # then rsync the sample as statements.json into the site pack

Usage:
  python3 sample_statements.py IN.json [-o OUT.json] [--top 200]
  python3 sample_statements.py IN.json --stdout
"""
from __future__ import annotations

import argparse
import heapq
import json
import sys
from pathlib import Path
from typing import Any, Dict, Iterator, List, Optional, Tuple

DEFAULT_TOP = 200
DEFAULT_MAX_QUERY_CHARS = 512


def _num(v: Any) -> float:
    try:
        return float(v)
    except (TypeError, ValueError):
        return 0.0


def _lat(row: dict) -> float:
    if row.get("serviceLatMs") is not None:
        return _num(row.get("serviceLatMs"))
    return _num(row.get("service_lat_ms"))


def _count(row: dict) -> float:
    if row.get("count") is not None:
        return _num(row.get("count"))
    return _num(row.get("success_count"))


def iter_rows_streaming(path: Path) -> Iterator[dict]:
    """Stream objects from {\"rows\":[...]} or a top-level JSON array."""
    decoder = json.JSONDecoder()
    with path.open("r", encoding="utf-8") as f:
        buf = f.read(1024 * 1024)
        if not buf:
            return
        stripped = buf.lstrip()
        if stripped.startswith("["):
            buf = stripped
        else:
            while True:
                rows_key = buf.find('"rows"')
                idx = buf.find("[", rows_key if rows_key >= 0 else 0)
                if idx >= 0 and (rows_key < 0 or idx > rows_key):
                    buf = buf[idx:]
                    break
                more = f.read(1024 * 1024)
                if not more:
                    return
                buf += more

        if not buf.startswith("["):
            return
        buf = buf[1:]
        while True:
            buf = buf.lstrip()
            if not buf:
                more = f.read(1024 * 1024)
                if not more:
                    return
                buf += more
                continue
            if buf[0] == "]":
                return
            if buf[0] == ",":
                buf = buf[1:]
                continue
            while True:
                try:
                    obj, end = decoder.raw_decode(buf)
                    if isinstance(obj, dict):
                        yield obj
                    buf = buf[end:]
                    break
                except json.JSONDecodeError:
                    more = f.read(1024 * 1024)
                    if not more:
                        return
                    buf += more


def load_rows(path: Path, *, stream_above_bytes: int = 8 * 1024 * 1024) -> List[dict]:
    if path.stat().st_size <= stream_above_bytes:
        data = json.loads(path.read_text(encoding="utf-8"))
        if isinstance(data, list):
            return [r for r in data if isinstance(r, dict)]
        if isinstance(data, dict):
            return [r for r in (data.get("rows") or []) if isinstance(r, dict)]
        return []
    return list(iter_rows_streaming(path))


def slim_row(row: dict, max_query_chars: int = DEFAULT_MAX_QUERY_CHARS) -> dict:
    """Keep gate/report fields; truncate long literal SQL for size only."""
    q = str(row.get("query") or row.get("id") or "")
    if len(q) > max_query_chars:
        q = q[: max_query_chars - 3] + "..."
    st = str(row.get("statementType") or row.get("statement_type") or "").strip() or "—"
    out = {
        "id": q,
        "query": q,
        "count": _count(row),
        "failedCount": _num(
            row.get("failedCount") if row.get("failedCount") is not None else row.get("failed")
        ),
        "rowsMean": _num(
            row.get("rowsMean") if row.get("rowsMean") is not None else row.get("rows_mean")
        ),
        "statementType": st,
        "serviceLatMs": _lat(row),
    }
    return out


def sample_top_by_latency(
    rows: Iterator[dict],
    *,
    top: int = DEFAULT_TOP,
    max_query_chars: int = DEFAULT_MAX_QUERY_CHARS,
) -> List[dict]:
    """Keep Top-N by serviceLatMs (min-heap). Prefer rows with count>0 and lat>0."""
    heap: List[Tuple[float, int, dict]] = []
    seq = 0
    for raw in rows:
        row = slim_row(raw, max_query_chars=max_query_chars)
        if _count(row) <= 0 and _lat(row) <= 0:
            continue
        # Rank: latency primary; count as weak tie-break via tiny epsilon
        score = _lat(row) + min(_count(row), 1e6) * 1e-12
        item = (score, seq, row)
        seq += 1
        if len(heap) < top:
            heapq.heappush(heap, item)
        elif score > heap[0][0]:
            heapq.heapreplace(heap, item)
    ranked = [r for _, _, r in sorted(heap, key=lambda x: x[0], reverse=True)]
    return ranked


def sample_file(
    src: Path,
    dest: Path,
    *,
    top: int = DEFAULT_TOP,
    max_query_chars: int = DEFAULT_MAX_QUERY_CHARS,
) -> Tuple[int, int]:
    """Returns (scanned_estimate, sample_rows). Writes {\"rows\": [...]}."""
    scanned = 0

    def counted() -> Iterator[dict]:
        nonlocal scanned
        for r in iter_rows_streaming(src) if src.stat().st_size > 8 * 1024 * 1024 else iter(load_rows(src)):
            scanned += 1
            yield r

    sample = sample_top_by_latency(
        counted(), top=top, max_query_chars=max_query_chars
    )
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(
        json.dumps({"rows": sample}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return scanned, len(sample)


def main(argv: Optional[List[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("input", type=Path)
    ap.add_argument("-o", "--output", type=Path, default=None)
    ap.add_argument("--stdout", action="store_true")
    ap.add_argument("--top", type=int, default=DEFAULT_TOP)
    ap.add_argument("--max-query-chars", type=int, default=DEFAULT_MAX_QUERY_CHARS)
    args = ap.parse_args(argv)

    src = args.input.expanduser().resolve()
    if not src.is_file():
        print(f"error: not found: {src}", file=sys.stderr)
        return 2

    if args.stdout:
        dest = Path("/dev/stdout")
        # write via sample_file needs a real path for size check — handle below
        rows_iter = (
            iter_rows_streaming(src)
            if src.stat().st_size > 8 * 1024 * 1024
            else iter(load_rows(src))
        )
        sample = sample_top_by_latency(
            rows_iter, top=args.top, max_query_chars=args.max_query_chars
        )
        sys.stdout.write(json.dumps({"rows": sample}, ensure_ascii=False, indent=2) + "\n")
        print(f"sample: {len(sample)} rows from {src}", file=sys.stderr)
        return 0

    dest = (
        args.output.expanduser().resolve()
        if args.output
        else src.with_name("statements.sample.json")
    )
    scanned, n = sample_file(
        src, dest, top=args.top, max_query_chars=args.max_query_chars
    )
    print(
        f"sample {src.name}: scanned≈{scanned} → {n} rows, "
        f"{dest.stat().st_size} bytes → {dest}",
        file=sys.stderr,
    )
    print(str(dest))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
