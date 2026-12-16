#!/usr/bin/env bash
# Load local lab secrets (never committed). Safe to source from any lab script.
#
# Search order:
#   1) $LAB_ENV_FILE
#   2) <repo>/config/lab.env
#   3) <repo>/.env.lab
#   4) $HOME/.config/dbench/lab.env
#
# Exports normalized aliases: DBENCH_OB_PASSWORD/OB_PASS, DBENCH_INFLUX_TOKEN/INFLUX_TOKEN.

dbench_lab_env_root() {
  if [[ -n "${DBENCH_FLOW_ROOT:-}" ]]; then
    printf '%s\n' "${DBENCH_FLOW_ROOT}"
    return 0
  fi
  local here
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
  printf '%s\n' "${here}"
}

dbench_load_lab_env() {
  local root candidate loaded=0
  root="$(dbench_lab_env_root)"
  for candidate in \
    "${LAB_ENV_FILE:-}" \
    "${root}/config/lab.env" \
    "${root}/.env.lab" \
    "${HOME}/.config/dbench/lab.env"; do
    [[ -n "${candidate}" && -f "${candidate}" ]] || continue
    set -a
    # shellcheck disable=SC1090
    # shellcheck source=/dev/null
    source "${candidate}"
    set +a
    loaded=1
    break
  done

  # Prefer DBENCH_* names; keep short aliases used by older scripts.
  if [[ -n "${DBENCH_OB_PASSWORD:-}" && -z "${OB_PASS:-}" ]]; then
    export OB_PASS="${DBENCH_OB_PASSWORD}"
  elif [[ -n "${OB_PASS:-}" && -z "${DBENCH_OB_PASSWORD:-}" ]]; then
    export DBENCH_OB_PASSWORD="${OB_PASS}"
  fi
  if [[ -n "${DBENCH_INFLUX_TOKEN:-}" && -z "${INFLUX_TOKEN:-}" ]]; then
    export INFLUX_TOKEN="${DBENCH_INFLUX_TOKEN}"
  elif [[ -n "${INFLUX_TOKEN:-}" && -z "${DBENCH_INFLUX_TOKEN:-}" ]]; then
    export DBENCH_INFLUX_TOKEN="${INFLUX_TOKEN}"
  fi

  if [[ "${DBENCH_LAB_ENV_VERBOSE:-0}" == "1" ]]; then
    if [[ "${loaded}" -eq 1 ]]; then
      echo "lab-env: loaded local secrets file" >&2
    else
      echo "lab-env: no config/lab.env (using process env only)" >&2
    fi
  fi
}

# Require OceanBase password for SQL checks that need it.
dbench_require_ob_password() {
  dbench_load_lab_env
  if [[ -z "${DBENCH_OB_PASSWORD:-${OB_PASS:-}}" ]]; then
    echo "ERROR: DBENCH_OB_PASSWORD / OB_PASS unset. Copy config/lab.env.example → config/lab.env" >&2
    return 2
  fi
  export OB_PASS="${OB_PASS:-${DBENCH_OB_PASSWORD}}"
  export DBENCH_OB_PASSWORD="${DBENCH_OB_PASSWORD:-${OB_PASS}}"
}
