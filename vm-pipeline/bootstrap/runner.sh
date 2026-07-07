#!/usr/bin/env bash
# Optional: register this VM as a GitHub Actions self-hosted runner for live CI on your hardware.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

RUNNER_VERSION="${RUNNER_VERSION:-2.323.0}"
RUNNER_DIR="${RUNNER_DIR:-$CURSOR_VM_HOME/actions-runner}"

usage() {
  cat <<EOF
Usage:
  runner.sh configure <repo>   # e.g. Dezocode/Monitor
  runner.sh start              # Start runner in tmux session
  runner.sh status             # Show runner + tmux status
  runner.sh stop               # Stop runner tmux session

Get a registration token:
  gh api -X POST repos/OWNER/REPO/actions/runners/registration-token --jq .token
EOF
}

configure_runner() {
  local repo="${1:-$CURSOR_VM_REPO}"
  require_cmd gh
  load_config

  local token owner name
  token="$(gh api -X POST "repos/${repo}/actions/runners/registration-token" --jq .token)"
  owner="${repo%%/*}"
  name="${RUNNER_NAME:-cursor-vm-$(hostname -s 2>/dev/null || hostname)}"

  mkdir -p "$RUNNER_DIR"
  cd "$RUNNER_DIR"

  if [[ ! -f ./config.sh ]]; then
    log_info "Downloading Actions runner v${RUNNER_VERSION}..."
    local arch os archive
    os="$(uname -s | tr '[:upper:]' '[:lower:]')"
    arch="$(uname -m)"
    case "$arch" in
      x86_64) arch="x64" ;;
      aarch64|arm64) arch="arm64" ;;
      *) log_error "Unsupported arch: $arch"; exit 1 ;;
    esac
    archive="actions-runner-${os}-${arch}-${RUNNER_VERSION}.tar.gz"
    curl -fsSLO "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/${archive}"
    tar xzf "$archive"
    rm -f "$archive"
  fi

  log_info "Configuring runner '${name}' for ${repo}..."
  ./config.sh --url "https://github.com/${repo}" --token "$token" --name "$name" --unattended --replace
  save_config
  log_success "Runner configured at $RUNNER_DIR"
}

start_runner() {
  require_cmd tmux
  if [[ ! -f "$RUNNER_DIR/run.sh" ]]; then
    log_error "Runner not configured. Run: runner.sh configure <repo>"
    exit 1
  fi

  local session="cursor-vm-runner"
  if tmux has-session -t "$session" 2>/dev/null; then
    log_warn "Runner tmux session already running: $session"
    return 0
  fi

  tmux new-session -d -s "$session" -c "$RUNNER_DIR" "./run.sh"
  log_success "Runner started in tmux session: $session"
  log_info "Attach: tmux attach -t $session"
}

stop_runner() {
  local session="cursor-vm-runner"
  if tmux has-session -t "$session" 2>/dev/null; then
    tmux kill-session -t "$session"
    log_success "Stopped tmux session: $session"
  else
    log_warn "No runner session found"
  fi
}

runner_status() {
  if [[ -f "$RUNNER_DIR/run.sh" ]]; then
    log_success "Runner installed: $RUNNER_DIR"
  else
    log_warn "Runner not configured"
  fi
  tmux ls 2>/dev/null | grep cursor-vm-runner || log_warn "Runner tmux session not running"
}

main() {
  ensure_dirs
  local cmd="${1:-status}"
  shift || true
  case "$cmd" in
    configure) configure_runner "${1:-}" ;;
    start)     start_runner ;;
    stop)      stop_runner ;;
    status)    runner_status ;;
    -h|--help|help) usage ;;
    *)
      log_error "Unknown command: $cmd"
      usage
      exit 1
      ;;
  esac
}

main "$@"
