#!/usr/bin/env python3
"""One-shot rename: habench → dbench-harness (paths + text). Run from repo root."""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SKIP_DIRS = {
    ".git",
    "node_modules",
    "target",
    "generated",
    "__pycache__",
    "dist",
}


def should_skip(path: Path) -> bool:
    if set(path.parts) & SKIP_DIRS:
        return True
    if path.suffix in {".class", ".jar", ".png", ".jpg", ".gif", ".webp", ".ico"}:
        return True
    return False


def git_mv(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.exists():
        return
    if (ROOT / ".git").exists() and shutil.which("git"):
        try:
            subprocess.check_call(["git", "mv", str(src), str(dst)], cwd=ROOT)
            return
        except subprocess.CalledProcessError:
            pass
    shutil.move(str(src), str(dst))


def move_java_tree() -> None:
    mapping = [
        (
            ROOT / "src/main/java/com/github/habench",
            ROOT / "src/main/java/cn/dbench/harness",
        ),
        (
            ROOT / "src/test/java/com/github/habench",
            ROOT / "src/test/java/cn/dbench/harness",
        ),
    ]
    for src, dst in mapping:
        if not src.exists():
            print(f"skip missing {src}")
            continue
        if dst.exists():
            print(f"already moved {dst}")
            continue
        print(f"move {src.relative_to(ROOT)} -> {dst.relative_to(ROOT)}")
        dst.parent.mkdir(parents=True, exist_ok=True)
        git_mv(src, dst)

    main = ROOT / "src/main/java/cn/dbench/harness/Habench.java"
    new_main = ROOT / "src/main/java/cn/dbench/harness/DbenchHarness.java"
    if main.exists() and not new_main.exists():
        print("rename Habench.java -> DbenchHarness.java")
        git_mv(main, new_main)


def rename_skills_and_docs() -> None:
    renames = [
        (
            ROOT / ".cursor/skills/habench-fault-types",
            ROOT / ".cursor/skills/dbench-harness-fault-types",
        ),
        (
            ROOT / ".cursor/skills/habench-generate-config",
            ROOT / ".cursor/skills/dbench-harness-generate-config",
        ),
        (
            ROOT / ".cursor/skills/habench-ha-report",
            ROOT / ".cursor/skills/dbench-harness-ha-report",
        ),
        (
            ROOT / ".cursor/skills/habench-lab-db-health",
            ROOT / ".cursor/skills/dbench-harness-lab-db-health",
        ),
        (
            ROOT / "docs/habench-platform-spec.md",
            ROOT / "docs/dbench-harness-platform-spec.md",
        ),
        (
            ROOT / "docs/habench-platform-hardening-design.md",
            ROOT / "docs/dbench-harness-platform-hardening-design.md",
        ),
        (
            ROOT / "docs/habench-test-plan.md",
            ROOT / "docs/dbench-harness-test-plan.md",
        ),
    ]
    for src, dst in renames:
        if src.exists() and not dst.exists():
            print(f"rename {src.relative_to(ROOT)} -> {dst.relative_to(ROOT)}")
            git_mv(src, dst)


def rewrite_text(content: str) -> str:
    replacements = [
        ("com.github.habench", "cn.dbench.harness"),
        ("HABENCH_", "DBENCH_"),
        ("HABENCH", "DBENCH"),
        ("-Dhabench.", "-Ddbench."),
        ("habench.report.", "dbench.report."),
        ("habench.run.dir", "dbench.run.dir"),
        ("habench.jar", "dbench-harness.jar"),
        ("/data/fyx/habenchmark", "/data/fyx/dbench-harness"),
        ("/data/fyx/habench", "/data/fyx/dbench-harness"),
        ("/sys/fs/cgroup/habench", "/sys/fs/cgroup/dbench"),
        ("oom_memcg=/habench/", "oom_memcg=/dbench/"),
        ("/habench/", "/dbench/"),
        ("/tmp/habench-lab.lock", "/tmp/dbench-harness-lab.lock"),
        ("habench-lab.lock", "dbench-harness-lab.lock"),
        ("habench-start-observer.sh", "dbench-harness-start-observer.sh"),
        ("habenchmark", "dbench-harness"),
        ("Habench", "DbenchHarness"),
        ("habench-ui", "dbench-harness-ui"),
        (".cursor/skills/habench-", ".cursor/skills/dbench-harness-"),
        ("skills/habench-", "skills/dbench-harness-"),
        ("docs/habench-", "docs/dbench-harness-"),
        ("name: habench-", "name: dbench-harness-"),
        ("# habench", "# dbench-harness"),
        ("habench Console", "dbench-harness Console"),
        ("habench", "dbench-harness"),
    ]
    content2 = content
    for old, new in replacements:
        content2 = content2.replace(old, new)

    content2 = re.sub(r"(?<![A-Z0-9_])HAB_", "DBENCH_", content2)
    content2 = content2.replace("hab_cgroup:", "dbench_cgroup:")
    content2 = content2.replace("hab_report_l2_lite", "dbench_report_l2_lite")
    content2 = content2.replace(
        "<groupId>cn.dbench.harness</groupId>", "<groupId>cn.dbench</groupId>"
    )
    return content2


def rewrite_files() -> int:
    n = 0
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for name in filenames:
            path = Path(dirpath) / name
            if should_skip(path):
                continue
            if path.resolve() == Path(__file__).resolve():
                continue
            try:
                raw = path.read_bytes()
            except OSError:
                continue
            if b"\0" in raw:
                continue
            try:
                text = raw.decode("utf-8")
            except UnicodeDecodeError:
                continue
            new = rewrite_text(text)
            if new != text:
                path.write_text(new, encoding="utf-8")
                n += 1
                print(f"rewrite {path.relative_to(ROOT)}")
    return n


def cleanup_empty_github_pkg() -> None:
    for p in [
        ROOT / "src/main/java/com/github/habench",
        ROOT / "src/test/java/com/github/habench",
        ROOT / "src/main/java/com/github",
        ROOT / "src/test/java/com/github",
        ROOT / "src/main/java/com",
        ROOT / "src/test/java/com",
    ]:
        if p.exists() and p.is_dir() and not any(p.iterdir()):
            p.rmdir()
            print(f"rmdir {p.relative_to(ROOT)}")


def sync_personal_skills() -> None:
    personal = Path.home() / ".cursor/skills"
    if not personal.is_dir():
        return
    for old_name, new_name in [
        ("habench-fault-types", "dbench-harness-fault-types"),
        ("habench-generate-config", "dbench-harness-generate-config"),
        ("habench-ha-report", "dbench-harness-ha-report"),
        ("habench-lab-db-health", "dbench-harness-lab-db-health"),
    ]:
        src = personal / old_name
        dst = personal / new_name
        if src.exists() and not dst.exists():
            print(f"personal skill: {src} -> {dst}")
            src.rename(dst)
        if dst.exists():
            for path in dst.rglob("*"):
                if not path.is_file() or path.suffix in {".pyc"}:
                    continue
                try:
                    text = path.read_text(encoding="utf-8")
                except (OSError, UnicodeDecodeError):
                    continue
                new = rewrite_text(text)
                if new != text:
                    path.write_text(new, encoding="utf-8")
                    print(f"rewrite personal {path}")


def main() -> int:
    os.chdir(ROOT)
    move_java_tree()
    rename_skills_and_docs()
    n = rewrite_files()
    cleanup_empty_github_pkg()
    sync_personal_skills()
    print(f"done, rewrote {n} files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
