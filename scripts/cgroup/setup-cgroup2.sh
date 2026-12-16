#!/usr/bin/env bash
# One-time (or after reboot) cgroup2 setup for DbenchHarness lab nodes.
#
#   sudo scripts/cgroup/setup-cgroup2.sh
#
# Creates /sys/fs/cgroup/dbench and enables cpu/memory controllers.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_common.sh
. "$ROOT/_common.sh"

if [[ "$(id -u)" -ne 0 ]]; then
  echo "setup-cgroup2: run as root (or sudo)" >&2
  exit 1
fi

dbench_cgroup_ensure_hierarchy

root="$(dbench_cgroup_root_path)"
echo "dbench-harness cgroup root: $root"
echo "controllers (root): $(tr '\n' ' ' < /sys/fs/cgroup/cgroup.controllers 2>/dev/null || echo '?')"
if [[ -r "$root/cgroup.controllers" ]]; then
  echo "controllers (dbench-harness): $(tr '\n' ' ' < "$root/cgroup.controllers")"
fi
if [[ -r "$root/cgroup.subtree_control" ]]; then
  echo "subtree_control: $(cat "$root/cgroup.subtree_control")"
fi
echo "setup-cgroup2: OK"
