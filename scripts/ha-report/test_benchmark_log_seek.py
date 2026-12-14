#!/usr/bin/env python3
"""benchmark.log window seek: avoid full scans on multi-GB shared logs."""

from __future__ import annotations

import importlib.util
import tempfile
import time
import unittest
from datetime import datetime
from pathlib import Path


def _load_mod():
    path = Path(__file__).resolve().parent / "generate_ha_report.py"
    spec = importlib.util.spec_from_file_location("generate_ha_report", path)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _line(ts: datetime, body: str) -> str:
    return f"{ts.strftime('%Y-%m-%d %H:%M:%S')},000 {body}\n"


class BenchmarkLogSeekTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.mod = _load_mod()

    def test_parse_tps_seeks_past_junk_prefix(self) -> None:
        mod = self.mod
        # Force seek/tail path even for modest files.
        mod._BENCHMARK_LOG_SEEK_BYTES = 1024
        # Tail small enough that the OLD noise prefix is excluded from the scan window.
        mod._BENCHMARK_LOG_TAIL_BYTES = 256 * 1024
        with tempfile.TemporaryDirectory() as td:
            log = Path(td) / "benchmark.log"
            # ~2MB of old noise (before window), then a few TPS lines in-window.
            old = datetime(2025, 1, 1, 12, 0, 0)
            chunks = []
            for i in range(40_000):
                chunks.append(_line(old, f"OLD noise line {i} " + ("x" * 40)))
            # Active experiment is appended at EOF — keep TPS in the trailing window.
            for i in range(5):
                t = datetime(2026, 12, 8, 10, 0, i)
                chunks.append(
                    _line(t, f"INFO - SysbenchLoadDriver TPS={100 + i}.0 totalTx={i}")
                )
            # A little post-window noise; hi_ms should stop before scanning forever.
            future = datetime(2026, 12, 8, 11, 0, 0)
            for i in range(200):
                chunks.append(_line(future, f"FUTURE noise {i} " + ("y" * 40)))
            log.write_text("".join(chunks), encoding="utf-8")
            self.assertGreater(log.stat().st_size, 2_000_000)

            # Window ms must use the same TZ interpretation as the parser (+8).
            start_ms = (
                datetime(2026, 12, 8, 10, 0, 0, tzinfo=mod.TZ_LOCAL).timestamp() * 1000.0
            )
            end_ms = start_ms + 10_000.0
            t0 = time.perf_counter()
            series = mod.parse_tps_from_benchmark_log(log, start_ms, end_ms)
            elapsed = time.perf_counter() - t0
            self.assertEqual(len(series), 5)
            self.assertAlmostEqual(series[0][1], 100.0)
            self.assertAlmostEqual(series[-1][1], 104.0)
            # Full scan of this file is noticeably slower; tail+seek should finish quickly.
            self.assertLess(elapsed, 2.0, f"seek parse too slow: {elapsed:.3f}s")

    def test_seek_disabled_still_works(self) -> None:
        mod = self.mod
        mod._BENCHMARK_LOG_SEEK_BYTES = 1024
        with tempfile.TemporaryDirectory() as td:
            log = Path(td) / "benchmark.log"
            t = datetime(2026, 12, 8, 11, 0, 0)
            log.write_text(
                _line(t, "INFO - SysbenchLoadDriver TPS=42.5 totalTx=1"),
                encoding="utf-8",
            )
            import os

            os.environ["HABENCH_BENCHMARK_LOG_SEEK"] = "0"
            try:
                start_ms = (
                    datetime(2026, 12, 8, 11, 0, 0, tzinfo=mod.TZ_LOCAL).timestamp()
                    * 1000.0
                )
                series = mod.parse_tps_from_benchmark_log(
                    log, start_ms, start_ms + 1000.0
                )
            finally:
                os.environ.pop("HABENCH_BENCHMARK_LOG_SEEK", None)
            self.assertEqual(len(series), 1)
            self.assertAlmostEqual(series[0][1], 42.5)


if __name__ == "__main__":
    unittest.main()
