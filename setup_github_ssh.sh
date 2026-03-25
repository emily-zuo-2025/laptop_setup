#!/bin/bash

# ============================================
#   GitHub SSH Setup Script for Mac
# ============================================

set -e  # Exit on any error

# --- Colors for output ---
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

print_step() { echo -e "\n${GREEN}==>${NC} $1"; }
print_warn() { echo -e "${YELLOW}[!]${NC} $1"; }
print_error() { echo -e "${RED}[✗]${NC} $1"; }
print_done() { echo -e "${GREEN}[✓]${NC} $1"; }

# ---- Step 1: Get email ----
print_step "Enter your GitHub email address:"
read -r EMAIL
if [[ -z "$EMAIL" ]]; then
  print_error "Email cannot be empty. Exiting."
  exit 1
fi

# ---- Step 2: Check for existing SSH key ----
print_step "Checking for existing SSH key..."
KEY_PATH="$HOME/.ssh/id_ed25519"

if [ -f "$KEY_PATH" ]; then
  print_warn "An SSH key already exists at $KEY_PATH"
  read -rp "Do you want to overwrite it? (y/N): " OVERWRITE
  if [[ "$OVERWRITE" != "y" && "$OVERWRITE" != "Y" ]]; then
    print_done "Using existing SSH key."
  else
    ssh-keygen -t ed25519 -C "$EMAIL" -f "$KEY_PATH" -N ""
    print_done "New SSH key generated."
  fi
else
  ssh-keygen -t ed25519 -C "$EMAIL" -f "$KEY_PATH" -N ""
  print_done "SSH key generated."
fi

# ---- Step 3: Start SSH agent and add key ----
print_step "Starting SSH agent and adding key..."
eval "$(ssh-agent -s)" > /dev/null
ssh-add --apple-use-keychain "$KEY_PATH" 2>/dev/null || ssh-add "$KEY_PATH"
print_done "SSH key added to agent."

# ---- Step 4: Configure ~/.ssh/config ----
print_step "Configuring ~/.ssh/config..."
SSH_CONFIG="$HOME/.ssh/config"

if grep -q "Host github.com" "$SSH_CONFIG" 2>/dev/null; then
  print_warn "GitHub entry already exists in ~/.ssh/config. Skipping."
else
  cat >> "$SSH_CONFIG" << EOF

Host github.com
  AddKeysToAgent yes
  UseKeychain yes
  IdentityFile ~/.ssh/id_ed25519
EOF
  chmod 600 "$SSH_CONFIG"
  print_done "SSH config updated."
fi

# ---- Step 5: Copy public key to clipboard ----
print_step "Copying public key to clipboard..."
pbcopy < "${KEY_PATH}.pub"
print_done "Public key copied to clipboard!"

# ---- Step 6: Instructions to add key to GitHub ----
echo ""
echo -e "${YELLOW}============================================${NC}"
echo -e "${YELLOW}  ACTION REQUIRED: Add key to GitHub${NC}"
echo -e "${YELLOW}============================================${NC}"
echo ""
echo "  Your public key is already copied to your clipboard."
echo ""
echo "  1. Open: https://github.com/settings/ssh/new"
echo "  2. Give it a title (e.g. 'My MacBook')"
echo "  3. Paste the key into the 'Key' field"
echo "  4. Click 'Add SSH key'"
echo ""
read -rp "Press Enter once you've added the key to GitHub..."

# ---- Step 7: Test the connection ----
print_step "Testing connection to GitHub..."
if ssh -T git@github.com 2>&1 | grep -q "successfully authenticated"; then
  print_done "Connected to GitHub successfully!"
else
  print_warn "Could not verify connection. You may need to wait a moment and run:"
  echo "         ssh -T git@github.com"
fi

# ---- Done ----
echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}  Setup Complete!${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""
echo "  • For NEW repos, clone using SSH:"
echo "    git clone git@github.com:USERNAME/REPO.git"
echo ""
echo "  • To update an EXISTING repo from HTTPS to SSH:"
echo "    git remote set-url origin git@github.com:USERNAME/REPO.git"
echo ""
