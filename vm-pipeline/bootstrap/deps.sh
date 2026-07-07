#!/usr/bin/env bash
# Install VM dependencies for GitHub + live pipeline output.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

install_apt_packages() {
  log_info "Installing system packages (apt)..."
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    ca-certificates curl git jq tmux unzip
}

install_gh_linux() {
  if command -v gh >/dev/null 2>&1; then
    log_success "GitHub CLI already installed: $(gh --version | head -1)"
    return 0
  fi

  log_info "Installing GitHub CLI..."
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg status=none
  sudo chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq gh
  log_success "GitHub CLI installed: $(gh --version | head -1)"
}

install_gh_macos() {
  if command -v gh >/dev/null 2>&1; then
    log_success "GitHub CLI already installed: $(gh --version | head -1)"
    return 0
  fi

  if command -v brew >/dev/null 2>&1; then
    log_info "Installing GitHub CLI via Homebrew..."
    brew install gh
    log_success "GitHub CLI installed"
    return 0
  fi

  log_error "Homebrew required on macOS. Install from https://brew.sh"
  exit 1
}

install_runner_deps() {
  log_info "Installing Actions runner prerequisites..."
  case "$(detect_os)" in
    linux)
      sudo apt-get install -y -qq libicu-dev 2>/dev/null || true
      ;;
    macos)
      ;;
  esac
}

main() {
  ensure_dirs
  case "$(detect_os)" in
    linux)
      install_apt_packages
      install_gh_linux
      ;;
    macos)
      install_gh_macos
      ;;
    *)
      log_error "Unsupported OS for bootstrap"
      exit 1
      ;;
  esac
  install_runner_deps
  log_success "VM dependencies ready"
}

main "$@"
