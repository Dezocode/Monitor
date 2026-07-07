#!/usr/bin/env bash
# Cursor VM Bootstrap + Pipeline — one-step installer
# Repository: https://github.com/Dezocode/Monitor
# Flow: Cursor iOS / Cloud Agent -> GitHub push -> VM sync -> test -> live output

set -euo pipefail

REPO="${CURSOR_VM_INSTALL_REPO:-Dezocode/Monitor}"
BRANCH="${CURSOR_VM_INSTALL_BRANCH:-main}"
INSTALL_ROOT="${CURSOR_VM_HOME:-$HOME/.cursor-vm}"
RAW_BASE="https://raw.githubusercontent.com/${REPO}/${BRANCH}/vm-pipeline"

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}ℹ️  $*${NC}"; }
log_success() { echo -e "${GREEN}✅ $*${NC}"; }
log_error()   { echo -e "${RED}❌ $*${NC}"; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || { log_error "Missing required command: $1"; exit 1; }
}

main() {
  require_cmd curl
  require_cmd bash

  echo "🚀 Cursor VM Bootstrap + Pipeline"
  echo "=================================="
  echo "Source: github.com/${REPO} (${BRANCH})"
  echo "Target: ${INSTALL_ROOT}"
  echo ""

  mkdir -p "$INSTALL_ROOT"
  local tmp
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT

  download() {
    local path="$1"
    local dest="$2"
    mkdir -p "$(dirname "$dest")"
    curl -fsSL "${RAW_BASE}/${path}" -o "$dest"
  }

  log_info "Downloading vm-pipeline..."
  download "lib/common.sh"              "$tmp/lib/common.sh"
  download "bootstrap/deps.sh"          "$tmp/bootstrap/deps.sh"
  download "bootstrap/github.sh"        "$tmp/bootstrap/github.sh"
  download "bootstrap/runner.sh"        "$tmp/bootstrap/runner.sh"
  download "pipeline/sync.sh"           "$tmp/pipeline/sync.sh"
  download "pipeline/test.sh"           "$tmp/pipeline/test.sh"
  download "pipeline/watch.sh"          "$tmp/pipeline/watch.sh"
  download "pipeline/run.sh"            "$tmp/pipeline/run.sh"
  download "cursor-vm"                  "$tmp/cursor-vm"
  download "verify-vm.sh"               "$tmp/verify-vm.sh"

  chmod +x "$tmp"/bootstrap/*.sh "$tmp"/pipeline/*.sh "$tmp/cursor-vm" "$tmp/verify-vm.sh"
  cp -R "$tmp/"* "$INSTALL_ROOT/"

  ln -sfn "$INSTALL_ROOT/cursor-vm" "$HOME/.local/bin/cursor-vm" 2>/dev/null || true
  mkdir -p "$HOME/.local/bin"
  ln -sfn "$INSTALL_ROOT/cursor-vm" "$HOME/.local/bin/cursor-vm"

  if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    log_info "Add to your shell profile: export PATH=\"\$HOME/.local/bin:\$PATH\""
  fi

  log_success "Installed cursor-vm CLI"
  echo ""
  echo "Next steps:"
  echo "  1. cursor-vm bootstrap          # auth GitHub as YOU (not Cursor integration)"
  echo "  2. cursor-vm runner configure Dezocode/Monitor   # optional self-hosted runner"
  echo "  3. cursor-vm run Dezocode/Monitor main --watch  # sync + test + live output"
  echo ""
  echo "After a Cursor iOS push lands on GitHub:"
  echo "  cursor-vm run --watch"
  echo "  cursor-vm watch actions Dezocode/Monitor"
}

main "$@"
