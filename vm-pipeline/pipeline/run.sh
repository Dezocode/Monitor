#!/usr/bin/env bash
# Full pipeline: GitHub push (from Cursor) -> VM sync -> test -> optional live watch.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

usage() {
  cat <<'EOF'
Usage:
  run.sh [owner/repo] [branch] [--watch]

Flow:
  1. Sync latest code from GitHub
  2. Run tests locally on the VM
  3. Optionally stream log output live (--watch)

This is the command to run after a Cursor iOS / Cloud Agent push lands on GitHub.
EOF
}

main() {
  local repo="${CURSOR_VM_REPO}"
  local branch="${CURSOR_VM_BRANCH}"
  local watch=false

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --watch) watch=true; shift ;;
      -h|--help|help) usage; exit 0 ;;
      *)
        if [[ "$repo" == "${CURSOR_VM_REPO}" && "$1" == *"/"* ]]; then
          repo="$1"
        elif [[ "$branch" == "${CURSOR_VM_BRANCH}" ]]; then
          branch="$1"
        else
          log_error "Unexpected argument: $1"
          usage
          exit 1
        fi
        shift
        ;;
    esac
  done

  ensure_dirs
  load_config

  log_info "Pipeline: ${repo}@${branch}"
  bash "$SCRIPT_DIR/sync.sh" "$repo" "$branch"

  if [[ "$watch" == true ]]; then
    bash "$SCRIPT_DIR/test.sh" &
    local test_pid=$!
    sleep 1
    bash "$SCRIPT_DIR/watch.sh" local || true
    wait "$test_pid"
  else
    bash "$SCRIPT_DIR/test.sh"
  fi
}

main "$@"
