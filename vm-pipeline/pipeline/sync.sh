#!/usr/bin/env bash
# Sync code from GitHub (pushed by Cursor iOS / Cloud Agent) into the VM workspace.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

WORKTREE="${CURSOR_VM_WORKTREE:-$CURSOR_VM_HOME/workspace/repo}"

usage() {
  cat <<EOF
Usage:
  sync.sh [owner/repo] [branch]

Defaults:
  repo   = ${CURSOR_VM_REPO}
  branch = ${CURSOR_VM_BRANCH}
EOF
}

sync_repo() {
  local repo="${1:-$CURSOR_VM_REPO}"
  local branch="${2:-$CURSOR_VM_BRANCH}"
  local url="https://github.com/${repo}.git"

  require_cmd git
  require_cmd gh
  load_config

  CURSOR_VM_REPO="$repo"
  CURSOR_VM_BRANCH="$branch"
  save_config

  if [[ ! -d "$WORKTREE/.git" ]]; then
    log_info "Cloning ${repo} (branch: ${branch})..."
    git clone --branch "$branch" "$url" "$WORKTREE"
  else
    log_info "Fetching latest from ${repo}:${branch}..."
    git -C "$WORKTREE" remote set-url origin "$url"
    git -C "$WORKTREE" fetch origin "$branch"
    git -C "$WORKTREE" checkout "$branch"
    git -C "$WORKTREE" pull --ff-only origin "$branch"
  fi

  local sha
  sha="$(git -C "$WORKTREE" rev-parse --short HEAD)"
  log_success "Synced ${repo}@${branch} (${sha})"
  echo "$sha"
}

main() {
  ensure_dirs
  sync_repo "${1:-}" "${2:-}"
}

main "$@"
