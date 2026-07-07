#!/usr/bin/env bash
# Shared helpers for VM bootstrap + pipeline scripts.

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

CURSOR_VM_HOME="${CURSOR_VM_HOME:-$HOME/.cursor-vm}"
CURSOR_VM_LOG_DIR="${CURSOR_VM_LOG_DIR:-$CURSOR_VM_HOME/logs}"
CURSOR_VM_RUNS_DIR="${CURSOR_VM_RUNS_DIR:-$CURSOR_VM_HOME/runs}"
CURSOR_VM_CONFIG="$CURSOR_VM_HOME/config.env"
CURSOR_VM_REPO="${CURSOR_VM_REPO:-Dezocode/Monitor}"
CURSOR_VM_BRANCH="${CURSOR_VM_BRANCH:-main}"

log_info()    { echo -e "${BLUE}ℹ️  $*${NC}"; }
log_success() { echo -e "${GREEN}✅ $*${NC}"; }
log_warn()    { echo -e "${YELLOW}⚠️  $*${NC}"; }
log_error()   { echo -e "${RED}❌ $*${NC}"; }
log_live()    { echo -e "${CYAN}▶ $*${NC}"; }

require_cmd() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "Required command not found: $cmd"
    exit 1
  fi
}

ensure_dirs() {
  mkdir -p "$CURSOR_VM_HOME" "$CURSOR_VM_LOG_DIR" "$CURSOR_VM_RUNS_DIR" "$CURSOR_VM_HOME/workspace"
}

load_config() {
  if [[ -f "$CURSOR_VM_CONFIG" ]]; then
    # shellcheck disable=SC1090
    source "$CURSOR_VM_CONFIG"
  fi
}

save_config() {
  ensure_dirs
  cat >"$CURSOR_VM_CONFIG" <<EOF
# Cursor VM pipeline config — generated $(date -u +%Y-%m-%dT%H:%M:%SZ)
CURSOR_VM_REPO="${CURSOR_VM_REPO}"
CURSOR_VM_BRANCH="${CURSOR_VM_BRANCH}"
CURSOR_VM_HOME="${CURSOR_VM_HOME}"
CURSOR_VM_LOG_DIR="${CURSOR_VM_LOG_DIR}"
CURSOR_VM_RUNS_DIR="${CURSOR_VM_RUNS_DIR}"
GITHUB_USER="${GITHUB_USER:-}"
RUNNER_NAME="${RUNNER_NAME:-cursor-vm-runner}"
EOF
}

detect_os() {
  case "$(uname -s)" in
    Linux)  echo "linux" ;;
    Darwin) echo "macos" ;;
    *)      echo "unknown" ;;
  esac
}

timestamp() {
  date -u +%Y%m%dT%H%M%SZ
}

latest_run_file() {
  local latest="" f mtime latest_mtime=0
  shopt -s nullglob
  for f in "$CURSOR_VM_RUNS_DIR"/*.log; do
    if mtime=$(stat -c '%Y' "$f" 2>/dev/null); then
      :
    else
      mtime=$(stat -f '%m' "$f")
    fi
    if [[ "$mtime" -gt "$latest_mtime" ]]; then
      latest_mtime=$mtime
      latest=$f
    fi
  done
  shopt -u nullglob
  [[ -n "$latest" ]] && echo "$latest"
}
