#!/usr/bin/env bash
# Watch live output: local test logs OR GitHub Actions runs from Cursor Cloud / iOS pushes.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

usage() {
  cat <<'EOF'
Usage:
  watch.sh local                 # tail -f latest local VM test log
  watch.sh actions [owner/repo]  # gh run watch on latest GitHub Actions run
  watch.sh actions --list        # list recent workflow runs

Examples:
  watch.sh local
  watch.sh actions Dezocode/Monitor
  watch.sh actions Dezocode/Monitor --list
EOF
}

watch_local() {
  load_config
  local log_file
  log_file="$(latest_run_file)"
  if [[ -z "$log_file" ]]; then
    log_error "No local test logs found. Run: pipeline/test.sh"
    exit 1
  fi
  log_info "Watching local log: $log_file"
  log_info "Press Ctrl+C to stop"
  tail -n 50 -f "$log_file"
}

watch_actions() {
  local repo="${1:-$CURSOR_VM_REPO}"
  shift || true
  require_cmd gh
  load_config

  if [[ "${1:-}" == "--list" ]]; then
    gh run list --repo "$repo" --limit 10
    return 0
  fi

  local run_id
  run_id="$(gh run list --repo "$repo" --limit 1 --json databaseId --jq '.[0].databaseId')"
  if [[ -z "$run_id" || "$run_id" == "null" ]]; then
    log_error "No workflow runs found for $repo"
    exit 1
  fi

  log_info "Watching GitHub Actions run ${run_id} on ${repo}"
  log_info "Press Ctrl+C to stop"
  gh run watch "$run_id" --repo "$repo" --exit-status
}

main() {
  ensure_dirs
  local mode="${1:-local}"
  shift || true
  case "$mode" in
    local)   watch_local ;;
    actions) watch_actions "${1:-}" "${2:-}" ;;
    -h|--help|help) usage ;;
    *)
      log_error "Unknown mode: $mode"
      usage
      exit 1
      ;;
  esac
}

main "$@"
