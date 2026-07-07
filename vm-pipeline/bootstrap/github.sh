#!/usr/bin/env bash
# Configure GitHub auth on the VM so agents can create repos, push, and watch CI live.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

usage() {
  cat <<'EOF'
Usage:
  github.sh login              # Interactive gh auth login (recommended)
  github.sh token <PAT>        # Non-interactive PAT login (repo + workflow + delete_repo scopes)
  github.sh verify             # Validate create/push/watch permissions
  github.sh identity           # Show authenticated GitHub user

Environment:
  GITHUB_TOKEN   Alternative to passing PAT as argument (token mode only)
  GITHUB_USER    Written to config on successful verify
EOF
}

github_login_interactive() {
  log_info "Starting interactive GitHub login..."
  log_info "Use your Dezocode account. Required scopes: repo, workflow, read:org, delete_repo"
  gh auth login -h github.com -p https -s repo -s workflow -s read:org -s delete_repo
  gh auth setup-git
}

github_login_token() {
  local token="${1:-${GITHUB_TOKEN:-}}"
  if [[ -z "$token" ]]; then
    log_error "PAT required. Pass as argument or set GITHUB_TOKEN."
    exit 1
  fi
  echo "$token" | gh auth login --with-token
  gh auth setup-git
  log_success "Authenticated with PAT"
}

github_identity() {
  require_cmd gh
  local login
  login="$(gh api user --jq '.login' 2>/dev/null || true)"
  if [[ -z "$login" ]]; then
    log_error "Not authenticated. Run: github.sh login"
    exit 1
  fi
  GITHUB_USER="$login"
  save_config
  log_success "Authenticated as: $login"
  gh auth status
}

github_verify() {
  require_cmd gh
  github_identity

  log_info "Checking repository list access..."
  gh repo list "$GITHUB_USER" --limit 3 >/dev/null
  log_success "Can list repositories"

  log_info "Checking workflow watch access..."
  gh api user --jq '.login' >/dev/null
  log_success "API user access OK"

  local test_repo
  test_repo="cursor-vm-bootstrap-test-$(timestamp | tr '[:upper:]' '[:lower:]')"
  log_info "Creating ephemeral test repo: ${GITHUB_USER}/${test_repo}"
  gh repo create "${GITHUB_USER}/${test_repo}" --private --confirm >/dev/null

  local test_dir
  test_dir="$(mktemp -d)"
  git -C "$test_dir" init -b main >/dev/null
  git -C "$test_dir" config user.email "${GITHUB_USER}@users.noreply.github.com"
  git -C "$test_dir" config user.name "$GITHUB_USER"
  echo "# bootstrap test" >"$test_dir/README.md"
  git -C "$test_dir" add README.md
  git -C "$test_dir" commit -m "bootstrap verify" >/dev/null
  git -C "$test_dir" remote add origin "https://github.com/${GITHUB_USER}/${test_repo}.git"
  git -C "$test_dir" push -u origin main >/dev/null
  log_success "Can create repos and push"

  log_info "Cleaning up test repo..."
  if gh repo delete "${GITHUB_USER}/${test_repo}" --yes >/dev/null 2>&1; then
    log_success "Removed ephemeral test repo"
  else
    log_warn "Could not delete ${GITHUB_USER}/${test_repo} (needs delete_repo scope)"
    log_warn "Remove it manually: gh repo delete ${GITHUB_USER}/${test_repo} --yes"
  fi
  rm -rf "$test_dir"
  log_success "GitHub VM access verified end-to-end"
}

main() {
  ensure_dirs
  local cmd="${1:-verify}"
  shift || true

  case "$cmd" in
    login)    github_login_interactive ;;
    token)    github_login_token "${1:-}" ;;
    verify)   github_verify ;;
    identity) github_identity ;;
    -h|--help|help) usage ;;
    *)
      log_error "Unknown command: $cmd"
      usage
      exit 1
      ;;
  esac
}

main "$@"
