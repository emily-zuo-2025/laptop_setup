#!/usr/bin/env bash
set -euo pipefail

# ---------------------------
# macOS Git + GitHub SSH Setup
# ---------------------------
# This script will:
#  1) Ensure Xcode Command Line Tools are installed
#  2) Generate an ed25519 SSH key (if missing)
#  3) Add the SSH key to the ssh-agent and macOS Keychain
#  4) Optionally upload the SSH public key to GitHub via GitHub CLI (gh) or open a browser
#  5) Configure global git user.name and user.email (if provided)
#  6) Optionally convert an existing repo remote from HTTPS to SSH
#  7) Test SSH connection to GitHub
#
# Usage (interactive):
#   bash setup_github_ssh.sh
#
# Usage (non-interactive with flags):
#   bash setup_github_ssh.sh \
#     --name "Your Name" \
#     --email "you@example.com" \
#     --github-username "yourhandle" \
#     --key-comment "you@example.com" \
#     --repo "/path/to/your/repo" \
#     --no-gh     # skip using GitHub CLI even if installed
#
# Notes:
#  - If you set a passphrase on the SSH key, macOS Keychain will remember it after first use.
#  - You can re-run safely; it is idempotent.

COLOR_GREEN='\033[0;32m'
COLOR_YELLOW='\033[1;33m'
COLOR_RED='\033[0;31m'
COLOR_RESET='\033[0m'

info() { echo -e "${COLOR_GREEN}[INFO]${COLOR_RESET} $*"; }
warn() { echo -e "${COLOR_YELLOW}[WARN]${COLOR_RESET} $*"; }
err()  { echo -e "${COLOR_RED}[ERROR]${COLOR_RESET} $*"; }

NAME=""
EMAIL=""
GH_USERNAME=""
KEY_COMMENT=""
REPO_PATH=""
USE_GH=1

while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) NAME="$2"; shift 2 ;;
    --email) EMAIL="$2"; shift 2 ;;
    --github-username) GH_USERNAME="$2"; shift 2 ;;
    --key-comment) KEY_COMMENT="$2"; shift 2 ;;
    --repo) REPO_PATH="$2"; shift 2 ;;
    --no-gh) USE_GH=0; shift 1 ;;
    *) warn "Unknown argument: $1"; shift ;;
  esac
done

# 0) Confirm macOS
if [[ "$(uname)" != "Darwin" ]]; then
  err "This script is intended for macOS (Darwin). Aborting."; exit 1
fi

# 1) Ensure Xcode Command Line Tools are installed
info "Checking Xcode Command Line Tools..."
if ! xcode-select -p >/dev/null 2>&1; then
  info "Installing Command Line Tools (this can take a few minutes)..."
  xcode-select --install || true
  info "If a dialog appeared, complete the installation and re-run this script if needed."
  # Wait until installed, up to ~10 minutes
  for i in {1..60}; do
    if xcode-select -p >/dev/null 2>&1; then break; fi
    sleep 10
  done
fi

if ! xcode-select -p >/dev/null 2>&1; then
  err "Command Line Tools not installed yet. Please complete the installer and re-run."; exit 1
fi
info "Command Line Tools present."

# 2) Generate SSH key (ed25519) if absent
SSH_DIR="$HOME/.ssh"
KEY_FILE="$SSH_DIR/id_ed25519"
PUB_FILE="$SSH_DIR/id_ed25519.pub"
mkdir -p "$SSH_DIR"
chmod 700 "$SSH_DIR"

if [[ -z "$KEY_COMMENT" ]]; then
  # prefer email as comment if provided
  if [[ -n "$EMAIL" ]]; then KEY_COMMENT="$EMAIL"; else KEY_COMMENT="$(whoami)@$(hostname)"; fi
fi

if [[ -f "$KEY_FILE" ]]; then
  info "SSH key already exists at $KEY_FILE"
else
  info "Generating a new ed25519 SSH key..."
  ssh-keygen -t ed25519 -C "$KEY_COMMENT" -f "$KEY_FILE" -N ""
fi

# 3) Start ssh-agent and add key (with Keychain integration)
info "Starting ssh-agent and adding key to Keychain..."
# Launch agent if not running
if ! pgrep -x ssh-agent >/dev/null; then
  eval "$(ssh-agent -s)"
fi

# macOS keychain helper
if [[ -f /usr/bin/ssh-add ]] && ssh-add -l >/dev/null 2>&1; then
  :
fi

# Prefer using macOS Keychain integration
if [[ -x /usr/bin/ssh-add ]]; then
  # shellcheck disable=SC2046
  /usr/bin/ssh-add --apple-use-keychain "$KEY_FILE" || true
else
  ssh-add "$KEY_FILE" || true
fi

# Ensure SSH config uses Keychain and loads keys automatically
SSH_CONFIG="$SSH_DIR/config"
if ! grep -q "UseKeychain yes" "$SSH_CONFIG" 2>/dev/null; then
  info "Configuring ~/.ssh/config for macOS Keychain and auto-add..."
  {
    echo "Host *"
    echo "  AddKeysToAgent yes"
    echo "  UseKeychain yes"
    echo "  IdentityFile ~/.ssh/id_ed25519"
  } >> "$SSH_CONFIG"
  chmod 600 "$SSH_CONFIG"
fi

# 4) Add key to GitHub (via gh if available and allowed)
PUBLIC_KEY_CONTENT=$(cat "$PUB_FILE")
ADDED_TO_GH=0

if [[ $USE_GH -eq 1 ]] && command -v gh >/dev/null 2>&1; then
  info "GitHub CLI detected. Attempting to authenticate and upload key..."
  if ! gh auth status >/dev/null 2>&1; then
    gh auth login -w || true
  fi
  if gh auth status >/dev/null 2>&1; then
    TITLE="$(hostname) SSH Key ($(date +%Y-%m-%d))"
    if gh ssh-key add "$PUB_FILE" --title "$TITLE" >/dev/null 2>&1; then
      ADDED_TO_GH=1
      info "SSH public key uploaded to GitHub with title: $TITLE"
    else
      warn "Failed to upload key via GitHub CLI. Will fall back to manual step."
    fi
  else
    warn "GitHub CLI auth not completed. Skipping automatic upload."
  fi
else
  if [[ $USE_GH -eq 0 ]]; then
    warn "Skipping GitHub CLI upload as requested (--no-gh)."
  else
    warn "GitHub CLI not found. You can install it with: brew install gh"
  fi
fi

if [[ $ADDED_TO_GH -eq 0 ]]; then
  info "Opening browser to add the SSH key manually..."
  if command -v open >/dev/null 2>&1; then
    open "https://github.com/settings/keys"
  fi
  echo "\nCopy this public key and paste it in GitHub > Settings > SSH and GPG keys > New SSH key:\n"
  echo "$PUBLIC_KEY_CONTENT"
  echo "\n(It's already in your clipboard if pbcopy is available.)"
  if command -v pbcopy >/dev/null 2>&1; then
    printf "%s" "$PUBLIC_KEY_CONTENT" | pbcopy
  fi
fi

# 5) Configure git identity if provided / prompt otherwise
if [[ -z "$NAME" ]]; then
  read -r -p "Enter your Git user.name (leave blank to skip): " NAME || true
fi
if [[ -n "$NAME" ]]; then
  git config --global user.name "$NAME" || true
  info "Set git user.name to '$NAME'"
fi

if [[ -z "$EMAIL" ]]; then
  read -r -p "Enter your Git user.email (leave blank to skip): " EMAIL || true
fi
if [[ -n "$EMAIL" ]]; then
  git config --global user.email "$EMAIL" || true
  info "Set git user.email to '$EMAIL'"
fi

# 6) Optionally switch an existing repo's remote to SSH
switch_remote() {
  local repo="$1"
  if [[ ! -d "$repo/.git" ]]; then
    warn "'$repo' does not appear to be a git repository. Skipping."
    return
  fi
  pushd "$repo" >/dev/null || return
  local current
  current=$(git remote get-url origin 2>/dev/null || echo "")
  if [[ -z "$current" ]]; then
    warn "No 'origin' remote found in $repo. Skipping."
    popd >/dev/null || true
    return
  fi
  if [[ "$current" == git@github.com:* ]]; then
    info "Origin already uses SSH: $current"
    popd >/dev/null || true
    return
  fi
  # Convert https://github.com/USER/REPO(.git) to git@github.com:USER/REPO.git
  local path
  path=$(echo "$current" | sed -E 's#^(https?://)?github.com/##; s#\.git$##')
  if [[ -n "$path" ]]; then
    local ssh_url="git@github.com:${path}.git"
    git remote set-url origin "$ssh_url"
    info "Updated origin to SSH: $ssh_url"
  else
    warn "Could not parse GitHub URL from: $current"
  fi
  popd >/dev/null || true
}

if [[ -z "$REPO_PATH" ]]; then
  read -r -p "Enter a path to a local GitHub repo to convert remote to SSH (or leave blank): " REPO_PATH || true
fi
if [[ -n "$REPO_PATH" ]]; then
  switch_remote "$REPO_PATH"
fi

# 7) Test SSH connectivity
info "Testing SSH connection to GitHub..."
ssh -T git@github.com || true

cat <<EOF
${COLOR_GREEN}
All set! Next steps:
  - If you added the key manually in the browser, ensure it is saved on GitHub.
  - Try using git in your repos:
      git pull
      git push
  - If you see any permission prompts for Keychain, choose 'Always Allow'.
${COLOR_RESET}
EOF
