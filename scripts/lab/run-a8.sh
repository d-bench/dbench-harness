#!/usr/bin/env bash
# Matrix A8: HA consistency 1h · distributed only · fault + RTO + accounting RPO.
# Plan: scripts/lab/A7-A9-PLAN.md
#
# Prerequisite: inject/recover under /data/fyx/dbench-harness/scripts/ha-node/
# (generate_a8_ha_1h.py writes those paths). Optional root-level symlinks:
#   for db in iotdb tdengine kaiwudb oceanbase tidb cockroachdb yugabyte; do
#     ln -sfn scripts/ha-node/${db}-inject.sh ${db}-inject.sh
#     ln -sfn scripts/ha-node/${db}-recover.sh ${db}-recover.sh
#   done
#
#   ./scripts/lab/run-a8.sh --dry-run
#   ./scripts/lab/run-a8.sh
#   ./scripts/lab/run-a8.sh --compare-only
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -f "${ROOT}/scripts/lab/generate_a8_ha_1h.py" ]]; then
  python3 "${ROOT}/scripts/lab/generate_a8_ha_1h.py" >/dev/null || true
fi
exec bash "$ROOT/scripts/lab/run-a-suite.sh" --suite a8 "$@"
