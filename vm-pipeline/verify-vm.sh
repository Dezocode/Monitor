#!/usr/bin/env bash
# Lightweight verification for VM pipeline (no macOS-only checks).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

errors=0

check() {
  local label="$1"
  shift
  if "$@"; then
    log_success "$label"
  else
    log_error "$label"
    errors=$((errors + 1))
  fi
}

log_info "Cursor VM pipeline verification"

check "cursor-vm CLI present" test -x "$SCRIPT_DIR/cursor-vm"
check "common.sh present" test -f "$SCRIPT_DIR/lib/common.sh"
check "install.sh present" test -f "$SCRIPT_DIR/install.sh"
check "pipeline/sync.sh present" test -x "$SCRIPT_DIR/pipeline/sync.sh"
check "pipeline/test.sh present" test -x "$SCRIPT_DIR/pipeline/test.sh"
check "pipeline/watch.sh present" test -x "$SCRIPT_DIR/pipeline/watch.sh"

if command -v gh >/dev/null 2>&1; then
  if gh auth status >/dev/null 2>&1; then
    log_success "GitHub CLI authenticated"
  else
    log_warn "GitHub CLI installed but not authenticated (run: cursor-vm bootstrap)"
  fi
else
  log_warn "GitHub CLI not installed yet (run: cursor-vm bootstrap)"
fi

if [[ $errors -eq 0 ]]; then
  log_success "VM pipeline structure OK"
  exit 0
fi

log_error "$errors verification check(s) failed"
exit 1
