#!/usr/bin/env bash
# Run project tests on the VM and stream output to a log the agent can tail live.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

WORKTREE="${CURSOR_VM_WORKTREE:-$CURSOR_VM_HOME/workspace/repo}"

usage() {
  cat <<'EOF'
Usage:
  test.sh [sync-first]

Runs available test suites in the synced repo and writes a timestamped log under:
  ~/.cursor-vm/runs/

If "sync-first" is passed, pulls latest from GitHub before testing.
EOF
}

discover_and_run_tests() {
  local repo_dir="$1"
  local log_file="$2"
  local failed=0

  {
    echo "===== Cursor VM Pipeline Test Run ====="
    echo "Started: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "Repo:    $repo_dir"
    echo "Commit:  $(git -C "$repo_dir" rev-parse HEAD 2>/dev/null || echo unknown)"
    echo "========================================"
    echo
  } | tee -a "$log_file"

  run_step() {
    local name="$1"
    shift
    log_live "Running: $name" | tee -a "$log_file"
    if "$@" >>"$log_file" 2>&1; then
      log_success "$name passed" | tee -a "$log_file"
    else
      log_error "$name failed" | tee -a "$log_file"
      failed=1
    fi
    echo | tee -a "$log_file"
  }

  if [[ -f "$repo_dir/vm-pipeline/verify-vm.sh" ]]; then
    run_step "vm-pipeline verify" bash "$repo_dir/vm-pipeline/verify-vm.sh"
  fi

  if [[ -f "$repo_dir/verify-install.sh" && "$(uname -s)" == "Darwin" ]]; then
    run_step "verify-install.sh" bash "$repo_dir/verify-install.sh"
  elif [[ -f "$repo_dir/verify-install.sh" ]]; then
    log_info "Skipping verify-install.sh (macOS only)" | tee -a "$log_file"
  fi

  if [[ -f "$repo_dir/package.json" ]] && command -v npm >/dev/null 2>&1; then
    if jq -e '.scripts.test' "$repo_dir/package.json" >/dev/null 2>&1; then
      run_step "npm test" bash -lc "cd '$repo_dir' && npm test"
    fi
  fi

  if [[ -f "$repo_dir/pyproject.toml" || -f "$repo_dir/setup.py" || -f "$repo_dir/requirements.txt" ]]; then
    if command -v pytest >/dev/null 2>&1 && [[ -d "$repo_dir/tests" || -d "$repo_dir/test" ]]; then
      run_step "pytest" bash -lc "cd '$repo_dir' && pytest -v"
    fi
  fi

  if [[ -f "$repo_dir/Makefile" ]] && grep -q '^test:' "$repo_dir/Makefile" 2>/dev/null; then
    run_step "make test" bash -lc "cd '$repo_dir' && make test"
  fi

  if [[ $failed -eq 0 ]]; then
    echo "RESULT: PASS" | tee -a "$log_file"
  else
    echo "RESULT: FAIL" | tee -a "$log_file"
    return 1
  fi
}

main() {
  ensure_dirs
  load_config

  if [[ "${1:-}" == "sync-first" ]]; then
    bash "$SCRIPT_DIR/sync.sh"
  elif [[ ! -d "$WORKTREE/.git" ]]; then
    log_info "No local sync found — cloning latest..."
    bash "$SCRIPT_DIR/sync.sh"
  fi

  local run_id log_file
  run_id="$(timestamp)"
  log_file="$CURSOR_VM_RUNS_DIR/${run_id}.log"
  ln -sfn "$log_file" "$CURSOR_VM_RUNS_DIR/latest.log"

  log_info "Test log: $log_file"
  discover_and_run_tests "$WORKTREE" "$log_file"
}

main "$@"
