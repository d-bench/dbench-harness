#!/usr/bin/env bash
# Shared cgroup2 helpers for DbenchHarness lab DB starts.
set -euo pipefail

dbench_cgroup_script_dir() {
  cd "$(dirname "${BASH_SOURCE[0]}")" && pwd
}

dbench_cgroup_repo_root() {
  local d
  d="$(dbench_cgroup_script_dir)"
  cd "$d/../.." && pwd
}

dbench_cgroup_config_path() {
  if [[ -n "${DBENCH_CGROUP_CONFIG:-}" ]]; then
    printf '%s' "$DBENCH_CGROUP_CONFIG"
    return 0
  fi
  local deployed="${DBENCH_CGROUP_DIR:-/data/fyx/dbench-harness/cgroup}/resource-profiles.yaml"
  if [[ -f "$deployed" ]]; then
    printf '%s' "$deployed"
    return 0
  fi
  printf '%s/config/resource-profiles.yaml' "$(dbench_cgroup_repo_root)"
}

dbench_cgroup_root_path() {
  if [[ -n "${DBENCH_CGROUP_ROOT:-}" ]]; then
    printf '%s' "$DBENCH_CGROUP_ROOT"
    return 0
  fi
  printf '%s' "/sys/fs/cgroup/dbench"
}

dbench_cgroup_sanitize_db() {
  local db="$1"
  db="$(printf '%s' "$db" | tr '[:upper:]' '[:lower:]')"
  db="${db//[^a-z0-9._-]/_}"
  printf '%s' "$db"
}

dbench_cgroup_leaf_path() {
  local db
  db="$(dbench_cgroup_sanitize_db "$1")"
  printf '%s/%s' "$(dbench_cgroup_root_path)" "$db"
}

dbench_cgroup_load_limits() {
  # Usage: dbench_cgroup_load_limits <db> [extra resolve_profile.py args...]
  local db="$1"
  shift
  local cfg resolver
  cfg="$(dbench_cgroup_config_path)"
  resolver="$(dbench_cgroup_script_dir)/resolve_profile.py"
  if [[ ! -x "$resolver" ]]; then
    echo "dbench_cgroup: missing $resolver" >&2
    return 1
  fi
  # shellcheck disable=SC2046
  eval "$(python3 "$resolver" --db "$db" --config "$cfg" "$@")"
}

dbench_cgroup_ensure_hierarchy() {
  local root leaf parent
  root="$(dbench_cgroup_root_path)"
  parent="$(dirname "$root")"

  if [[ ! -d /sys/fs/cgroup ]]; then
    echo "dbench_cgroup: /sys/fs/cgroup not found (need cgroup v2)" >&2
    return 1
  fi

  if [[ "$(stat -fc %T "$parent" 2>/dev/null || echo "")" != cgroup2fs ]]; then
    echo "dbench_cgroup: WARN expected cgroup v2 unified hierarchy under $parent" >&2
  fi

  if [[ ! -d "$root" ]]; then
    mkdir -p "$root"
  fi

  # Enable cpu/memory on root → dbench-harness (best effort; may already be set).
  if [[ -w "$parent/cgroup.subtree_control" ]]; then
    grep -qE '(^| )cpu($| )' "$parent/cgroup.subtree_control" 2>/dev/null \
      || echo "+cpu" >>"$parent/cgroup.subtree_control" 2>/dev/null || true
    grep -qE '(^| )memory($| )' "$parent/cgroup.subtree_control" 2>/dev/null \
      || echo "+memory" >>"$parent/cgroup.subtree_control" 2>/dev/null || true
  fi
  if [[ -w "$root/cgroup.subtree_control" ]]; then
    grep -qE '(^| )cpu($| )' "$root/cgroup.subtree_control" 2>/dev/null \
      || echo "+cpu" >>"$root/cgroup.subtree_control" 2>/dev/null || true
    grep -qE '(^| )memory($| )' "$root/cgroup.subtree_control" 2>/dev/null \
      || echo "+memory" >>"$root/cgroup.subtree_control" 2>/dev/null || true
  fi
}

dbench_cgroup_normalize_cpu_max() {
  # Normalize cgroup v2 cpu.max to "QUOTA PERIOD" (default period 100000).
  local s="$1" q p
  s="${s//$'\r'/}"
  read -r q p <<<"${s}"
  if [[ -z "${q}" || "${q}" == "?" ]]; then
    printf '?'
    return 0
  fi
  if [[ "${q}" == "max" ]]; then
    printf 'max'
    return 0
  fi
  p="${p:-100000}"
  printf '%s %s' "${q}" "${p}"
}

dbench_cgroup_cpu_max_matches() {
  local actual="$1" expected="$2"
  local an en
  an="$(dbench_cgroup_normalize_cpu_max "${actual}")"
  en="$(dbench_cgroup_normalize_cpu_max "${expected}")"
  [[ "${an}" == "${en}" ]]
}

dbench_cgroup_apply_limits() {
  local db="$1"
  local leaf
  leaf="$(dbench_cgroup_leaf_path "$db")"
  dbench_cgroup_ensure_hierarchy
  mkdir -p "$leaf" 2>/dev/null || true

  # Leaf files are root-owned. db-start.sh often runs as fengyouxu (OceanBase
  # observer uid); writing cpu.max then fails with set -e and aborts start.
  if [[ ! -w "$leaf/cpu.max" && ! -w "$leaf" ]]; then
    echo "dbench_cgroup: WARN skip apply_limits db=${db} leaf=${leaf} (not writable by uid=$(id -u); start continues, root should apply/reattach)" >&2
    return 0
  fi

  if [[ "${DBENCH_CG_CPU_MAX:-max}" != "max" ]]; then
    echo "${DBENCH_CG_CPU_MAX}" >"$leaf/cpu.max" 2>/dev/null \
      || echo "dbench_cgroup: WARN cannot write ${leaf}/cpu.max" >&2
  else
    echo max >"$leaf/cpu.max" 2>/dev/null || true
  fi

  if [[ "${DBENCH_CG_MEMORY_MAX:-max}" != "max" ]]; then
    echo "${DBENCH_CG_MEMORY_MAX}" >"$leaf/memory.max" 2>/dev/null \
      || echo "dbench_cgroup: WARN cannot write ${leaf}/memory.max" >&2
  else
    echo max >"$leaf/memory.max" 2>/dev/null || true
  fi
}

dbench_cgroup_state_dir() {
  local d="${DBENCH_CGROUP_STATE_DIR:-/var/lib/dbench/cgroup-active}"
  if mkdir -p "$d" 2>/dev/null && [[ -w "$d" ]]; then
    printf '%s' "$d"
    return 0
  fi
  if [[ -n "${DBENCH_CGROUP_STATE_DIR:-}" ]]; then
    echo "dbench_cgroup: cannot write state dir ${DBENCH_CGROUP_STATE_DIR}" >&2
    return 1
  fi
  d="$(dbench_cgroup_script_dir)/active"
  mkdir -p "$d"
  printf '%s' "$d"
}

dbench_cgroup_stamp_file() {
  local dir
  dir="$(dbench_cgroup_state_dir)"
  printf '%s/%s' "$dir" "$(dbench_cgroup_sanitize_db "$1")"
}

dbench_cgroup_keeper_pidfile() {
  local dir
  dir="$(dbench_cgroup_state_dir)"
  printf '%s/%s.keeper.pid' "$dir" "$(dbench_cgroup_sanitize_db "$1")"
}

dbench_cgroup_write_stamp() {
  local db="$1" f tmp
  f="$(dbench_cgroup_stamp_file "$db")"
  tmp="${f}.tmp.$$"
  cat >"$tmp" <<EOF
profile=${DBENCH_CG_PROFILE:-}
cpu_max=${DBENCH_CG_CPU_MAX:-max}
memory_max=${DBENCH_CG_MEMORY_MAX:-max}
EOF
  mv -f "$tmp" "$f"
}

dbench_cgroup_read_stamp_profile() {
  local f
  f="$(dbench_cgroup_stamp_file "$1")" || return 0
  [[ -f "$f" ]] || return 0
  awk -F= '$1=="profile" { print $2; exit }' "$f"
}

dbench_cgroup_clear_stamp() {
  local f
  f="$(dbench_cgroup_stamp_file "$1")" || return 0
  rm -f "$f"
}

dbench_cgroup_keeper_stop() {
  local db="$1" pidfile pid i
  pidfile="$(dbench_cgroup_keeper_pidfile "$db")" || return 0
  [[ -f "$pidfile" ]] || return 0
  pid="$(tr -d '[:space:]' <"$pidfile" 2>/dev/null || true)"
  if [[ -n "$pid" ]]; then
    kill "$pid" 2>/dev/null || true
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.1
    done
    kill -9 "$pid" 2>/dev/null || true
  fi
  rm -f "$pidfile"
}

dbench_cgroup_keeper_start() {
  local db="$1" dir pidfile pid self
  dir="$(dbench_cgroup_state_dir)"
  pidfile="${dir}/$(dbench_cgroup_sanitize_db "$db").keeper.pid"
  if [[ -f "$pidfile" ]]; then
    pid="$(tr -d '[:space:]' <"$pidfile" 2>/dev/null || true)"
    if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
      return 0
    fi
  fi
  self="$(dbench_cgroup_script_dir)/limit-keeper.sh"
  [[ -f "$self" ]] || return 0
  # The child must see the same stamp directory this process just wrote.
  nohup env DBENCH_CGROUP_STATE_DIR="$dir" bash "$self" "$db" >>"${dir}/$(dbench_cgroup_sanitize_db "$db").keeper.log" 2>&1 &
  echo $! >"$pidfile"
}

# Drop a previously applied cap. Only for an explicit unlimited request.
dbench_cgroup_release() {
  local db="$1" leaf
  dbench_cgroup_keeper_stop "$db"
  dbench_cgroup_clear_stamp "$db"
  leaf="$(dbench_cgroup_leaf_path "$db")"
  if [[ -d "$leaf" ]]; then
    echo max >"$leaf/cpu.max" 2>/dev/null || true
    echo max >"$leaf/memory.max" 2>/dev/null || true
  fi
}

dbench_cgroup_move_pid() {
  local db="$1"
  local pid="$2"
  local leaf procs keeper
  leaf="$(dbench_cgroup_leaf_path "$db")"
  procs="$leaf/cgroup.procs"
  [[ -d "$leaf" ]] || return 0
  [[ "$pid" =~ ^[0-9]+$ ]] || return 0
  [[ -e "/proc/$pid" ]] || return 0
  local pidfile=""
  pidfile="$(dbench_cgroup_keeper_pidfile "$db" 2>/dev/null || true)"
  if [[ -n "$pidfile" && -f "$pidfile" ]]; then
    keeper="$(tr -d '[:space:]' <"$pidfile" 2>/dev/null || true)"
    [[ -n "$keeper" && "$pid" == "$keeper" ]] && return 0
  fi
  echo "$pid" >>"$procs" 2>/dev/null || true
}

dbench_cgroup_patterns_for_db() {
  local db="$1"
  local cfg py
  cfg="$(dbench_cgroup_config_path)"
  py="$(dbench_cgroup_script_dir)/resolve_profile.py"
  python3 - "$db" "$cfg" <<'PY'
import sys
from pathlib import Path

db, cfg_path = sys.argv[1], Path(sys.argv[2])
try:
    import yaml
except ImportError:
    sys.exit(0)
raw = yaml.safe_load(cfg_path.read_text(encoding="utf-8")) or {}
patterns = (raw.get("db_process_patterns") or {}).get(db) or []
for p in patterns:
    print(p)
PY
}

dbench_cgroup_reattach_pids() {
  local db="$1"
  local leaf moved=0
  leaf="$(dbench_cgroup_leaf_path "$db")"
  [[ -d "$leaf" ]] || return 0

  local pat
  while IFS= read -r pat; do
    [[ -n "$pat" ]] || continue
    if [[ "$pat" == pattern:* ]]; then
      local regex="${pat#pattern:}"
      local pid
      while read -r pid; do
        dbench_cgroup_move_pid "$db" "$pid"
        moved=1
      done < <(pgrep -f "$regex" 2>/dev/null || true)
    else
      local pid
      while read -r pid; do
        dbench_cgroup_move_pid "$db" "$pid"
        moved=1
      done < <(pgrep -x "$pat" 2>/dev/null || true)
    fi
  done < <(dbench_cgroup_patterns_for_db "$db")

  if [[ "$moved" -eq 0 ]]; then
    return 0
  fi
}

dbench_cgroup_run_in_leaf() {
  # Run command with current shell moved into leaf (children inherit).
  local db="$1"
  shift
  local leaf
  leaf="$(dbench_cgroup_leaf_path "$db")"
  (
    echo $$ >"$leaf/cgroup.procs"
    exec "$@"
  )
}
