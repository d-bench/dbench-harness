#!/usr/bin/env bash
# Shared helpers for HA inject/recover scripts. Sourced by sibling scripts.
#
# Env resolution (first hit wins):
#   1) DBENCH_NODE_ENV (explicit)
#   2) $here/node.env.<db>  where <db> is inferred from script name
#      (tidb-recover.sh → node.env.tidb, kaiwudb-recover.sh → node.env.kaiwudb)
#   3) $here/node.env       (legacy single-file; avoid for multi-db hosts)

dbench_db_from_script() {
  local base="${1:-}"
  base="$(basename "$base")"
  base="${base%-inject.sh}"
  base="${base%-recover.sh}"
  printf '%s' "$base"
}

dbench_resolve_node_env() {
  local here="$1"
  local script_base="${2:-}"
  if [[ -n "${DBENCH_NODE_ENV:-}" ]]; then
    printf '%s' "$DBENCH_NODE_ENV"
    return 0
  fi
  local db
  db="$(dbench_db_from_script "$script_base")"
  if [[ -n "$db" && -f "$here/node.env.$db" ]]; then
    printf '%s' "$here/node.env.$db"
    return 0
  fi
  printf '%s' "$here/node.env"
}

dbench_load_node_env() {
  # Caller: dbench_load_node_env "$(cd "$(dirname "$0")" && pwd)" "$(basename "$0")"
  local here="${1:-}"
  local script_base="${2:-}"
  if [[ -z "$here" ]]; then
    here="$(cd "$(dirname "${BASH_SOURCE[1]:-${BASH_SOURCE[0]}}")" && pwd)"
  fi
  if [[ -z "$script_base" ]]; then
    script_base="$(basename "${BASH_SOURCE[1]:-${BASH_SOURCE[0]}}")"
  fi
  local script_env
  script_env="$(dbench_resolve_node_env "$here" "$script_base")"
  if [[ ! -f "$script_env" ]]; then
    local db
    db="$(dbench_db_from_script "$script_base")"
    echo "dbench-harness: missing node env at $script_env" >&2
    echo "Expected node.env.${db:-<db>} (or DBENCH_NODE_ENV / legacy node.env)." >&2
    echo "Install with: python3 scripts/ha-node/install_bundle.py --bundle generated/ha-node-bundle/<db> ..." >&2
    exit 1
  fi
  set -a
  # shellcheck disable=SC1090
  . "$script_env"
  set +a
  # Soft check: warn if DBENCH_DB disagrees with script family (do not hard-fail legacy files).
  local expect
  expect="$(dbench_db_from_script "$script_base")"
  if [[ -n "${DBENCH_DB:-}" && -n "$expect" && "$DBENCH_DB" != "$expect" ]]; then
    echo "dbench-harness: WARN $script_env has DBENCH_DB=${DBENCH_DB} but script expects ${expect}" >&2
  fi
}

dbench_require() {
  local missing=0
  local key
  for key in "$@"; do
    if [[ -z "${!key:-}" ]]; then
      echo "dbench-harness: node.env missing required $key" >&2
      missing=1
    fi
  done
  if [[ "$missing" -ne 0 ]]; then
    exit 1
  fi
}

dbench_port_listening() {
  local port="$1"
  ss -lnt 2>/dev/null | grep -qE ":${port}( |$)"
}

dbench_cgroup_dir() {
  if [[ -n "${DBENCH_CGROUP_DIR:-}" && -x "${DBENCH_CGROUP_DIR}/db-reattach.sh" ]]; then
    printf '%s' "$DBENCH_CGROUP_DIR"
    return 0
  fi
  local deployed="/data/fyx/dbench-harness/cgroup"
  if [[ -x "$deployed/db-reattach.sh" ]]; then
    printf '%s' "$deployed"
    return 0
  fi
  local here repo
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  repo="$(cd "$here/../cgroup" && pwd)"
  if [[ -x "$repo/db-reattach.sh" ]]; then
    printf '%s' "$repo"
    return 0
  fi
  return 1
}

dbench_cgroup_reattach() {
  local db="$1"
  local cg
  cg="$(dbench_cgroup_dir)" || return 0
  "$cg/db-reattach.sh" "$db" 2>/dev/null || true
}

dbench_lab_start_script() {
  local db="$1"
  local explicit="" key
  case "$db" in
    kaiwudb) for key in DBENCH_KW_START DBENCH_KAIWUDB_START; do explicit="${!key:-}"; [[ -n "$explicit" ]] && break; done ;;
    cockroachdb) for key in DBENCH_CRDB_START DBENCH_COCKROACHDB_START; do explicit="${!key:-}"; [[ -n "$explicit" ]] && break; done ;;
    tidb) for key in DBENCH_TIDB_START; do explicit="${!key:-}"; [[ -n "$explicit" ]] && break; done ;;
    yugabyte) for key in DBENCH_YB_START DBENCH_YUGABYTE_START; do explicit="${!key:-}"; [[ -n "$explicit" ]] && break; done ;;
    oceanbase) for key in DBENCH_OB_START_SCRIPT DBENCH_OCEANBASE_START; do explicit="${!key:-}"; [[ -n "$explicit" ]] && break; done ;;
    *)
      key="DBENCH_${db}_START"
      key="${key//-/_}"
      explicit="${!key:-}"
      ;;
  esac
  if [[ -n "$explicit" && -f "$explicit" ]]; then
    printf '%s' "$explicit"
    return 0
  fi
  local here deployed
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  for deployed in \
    "/data/fyx/dbench-harness/lab-start/${db}-start.sh" \
    "/data/fyx/${db}/start.sh" \
    "$here/../lab-start/${db}-start.sh"; do
    if [[ -f "$deployed" ]]; then
      printf '%s' "$deployed"
      return 0
    fi
  done
  return 1
}
