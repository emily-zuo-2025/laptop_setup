#!/bin/bash

# =============================================================================
#  macOS Terminal Setup Script
#  iTerm2 + Zsh + Oh My Zsh + Powerlevel10k + Plugins + CLI Tools
# =============================================================================

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Logging helpers
info()    { echo -e "${CYAN}[INFO]${NC}  $1"; }
success() { echo -e "${GREEN}[OK]${NC}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }
section() { echo -e "\n${BOLD}${CYAN}══════════════════════════════════════${NC}"; \
            echo -e "${BOLD}${CYAN}  $1${NC}"; \
            echo -e "${BOLD}${CYAN}══════════════════════════════════════${NC}\n"; }

# Confirm macOS
if [[ "$(uname)" != "Darwin" ]]; then
  error "This script is intended for macOS only."
fi

echo -e "\n${BOLD}🚀 macOS Terminal Setup Script${NC}"
echo -e "This will install: Homebrew, iTerm2, Zsh, Oh My Zsh,"
echo -e "Powerlevel10k, plugins, and essential CLI tools.\n"
read -rp "Continue? (y/n): " confirm
[[ "$confirm" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 0; }

# =============================================================================
# STEP 1 — Homebrew
# =============================================================================
section "Step 1: Homebrew"

if command -v brew &>/dev/null; then
  success "Homebrew already installed. Updating..."
  brew update
else
  info "Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  # Add Homebrew to PATH for Apple Silicon
  if [[ "$(uname -m)" == "arm64" ]]; then
    info "Apple Silicon detected — adding Homebrew to PATH..."
    echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
  success "Homebrew installed."
fi

# =============================================================================
# STEP 2 — iTerm2
# =============================================================================
section "Step 2: iTerm2"

if [[ -d "/Applications/iTerm.app" ]]; then
  success "iTerm2 already installed."
else
  info "Installing iTerm2..."
  brew install --cask iterm2
  success "iTerm2 installed."
fi

# =============================================================================
# STEP 3 — Nerd Font
# =============================================================================
section "Step 3: MesloLGS Nerd Font"

info "Installing MesloLGS Nerd Font..."
brew tap homebrew/cask-fonts 2>/dev/null || true
brew install --cask font-meslo-lg-nerd-font 2>/dev/null && \
  success "MesloLGS Nerd Font installed." || \
  warn "Font may already be installed. Skipping."

# =============================================================================
# STEP 4 — Oh My Zsh
# =============================================================================
section "Step 4: Oh My Zsh"

if [[ -d "$HOME/.oh-my-zsh" ]]; then
  success "Oh My Zsh already installed."
else
  info "Installing Oh My Zsh..."
  RUNZSH=no CHSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
  success "Oh My Zsh installed."
fi

ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

# =============================================================================
# STEP 5 — Powerlevel10k Theme
# =============================================================================
section "Step 5: Powerlevel10k Theme"

P10K_DIR="$ZSH_CUSTOM/themes/powerlevel10k"
if [[ -d "$P10K_DIR" ]]; then
  success "Powerlevel10k already installed."
else
  info "Installing Powerlevel10k..."
  git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$P10K_DIR"
  success "Powerlevel10k installed."
fi

# Set theme in .zshrc
if grep -q 'ZSH_THEME=' "$HOME/.zshrc"; then
  sed -i '' 's|ZSH_THEME=.*|ZSH_THEME="powerlevel10k/powerlevel10k"|' "$HOME/.zshrc"
else
  echo 'ZSH_THEME="powerlevel10k/powerlevel10k"' >> "$HOME/.zshrc"
fi
success "Powerlevel10k set as ZSH theme."

# =============================================================================
# STEP 6 — Zsh Plugins
# =============================================================================
section "Step 6: Zsh Plugins"

install_plugin() {
  local name="$1"
  local repo="$2"
  local dir="$ZSH_CUSTOM/plugins/$name"
  if [[ -d "$dir" ]]; then
    success "$name already installed."
  else
    info "Installing $name..."
    git clone --depth=1 "$repo" "$dir"
    success "$name installed."
  fi
}

install_plugin "zsh-autosuggestions"     "https://github.com/zsh-users/zsh-autosuggestions"
install_plugin "zsh-syntax-highlighting" "https://github.com/zsh-users/zsh-syntax-highlighting.git"
install_plugin "zsh-completions"         "https://github.com/zsh-users/zsh-completions"

# Update plugins line in .zshrc
PLUGINS_LINE='plugins=(git zsh-autosuggestions zsh-syntax-highlighting zsh-completions z macos docker)'
if grep -q '^plugins=' "$HOME/.zshrc"; then
  sed -i '' "s|^plugins=.*|$PLUGINS_LINE|" "$HOME/.zshrc"
else
  echo "$PLUGINS_LINE" >> "$HOME/.zshrc"
fi
success "Plugins configured in .zshrc."

# =============================================================================
# STEP 7 — Essential CLI Tools
# =============================================================================
section "Step 7: Essential CLI Tools"

TOOLS=(eza bat fd fzf ripgrep zoxide tldr htop git-delta)

for tool in "${TOOLS[@]}"; do
  if brew list "$tool" &>/dev/null; then
    success "$tool already installed."
  else
    info "Installing $tool..."
    brew install "$tool"
    success "$tool installed."
  fi
done

# fzf shell integration
if [[ ! -f "$HOME/.fzf.zsh" ]]; then
  info "Setting up fzf shell integration..."
  "$(brew --prefix)/opt/fzf/install" --all --no-bash --no-fish
fi

# =============================================================================
# STEP 8 — .zshrc Aliases & Configuration
# =============================================================================
section "Step 8: Aliases & .zshrc Configuration"

ALIASES_MARKER="# === Custom Aliases (added by setup script) ==="

if grep -q "$ALIASES_MARKER" "$HOME/.zshrc"; then
  warn "Aliases already present in .zshrc. Skipping."
else
  info "Writing aliases to .zshrc..."
  cat >> "$HOME/.zshrc" << 'EOF'

# === Custom Aliases (added by setup script) ===

# Better defaults
alias ls='eza --icons --group-directories-first'
alias ll='eza -la --icons --group-directories-first'
alias lt='eza --tree --icons --level=2'
alias cat='bat'
alias find='fd'
alias grep='rg'

# Git shortcuts
alias gs='git status'
alias ga='git add'
alias gc='git commit -m'
alias gp='git push'
alias gl='git log --oneline --graph --decorate'
alias gco='git checkout'
alias gb='git branch'

# Navigation
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias ~='cd ~'

# Utilities
alias reload='source ~/.zshrc'
alias zshconfig='${EDITOR:-nano} ~/.zshrc'
alias ip='curl ifconfig.me'
alias flush='dscacheutil -flushcache && killall -HUP mDNSResponder'

# fzf + zoxide integration
[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
eval "$(zoxide init zsh)"
EOF
  success "Aliases written to .zshrc."
fi

# =============================================================================
# STEP 9 — Optional Power-Ups
# =============================================================================
section "Step 9: Optional Tools (nvm, pyenv, gh)"

read -rp "Install nvm (Node Version Manager)? (y/n): " install_nvm
if [[ "$install_nvm" =~ ^[Yy]$ ]]; then
  brew install nvm
  mkdir -p "$HOME/.nvm"
  grep -q 'NVM_DIR' "$HOME/.zshrc" || cat >> "$HOME/.zshrc" << 'EOF'

# nvm
export NVM_DIR="$HOME/.nvm"
[ -s "$(brew --prefix)/opt/nvm/nvm.sh" ] && source "$(brew --prefix)/opt/nvm/nvm.sh"
[ -s "$(brew --prefix)/opt/nvm/etc/bash_completion.d/nvm" ] && source "$(brew --prefix)/opt/nvm/etc/bash_completion.d/nvm"
EOF
  success "nvm installed."
fi

read -rp "Install pyenv (Python Version Manager)? (y/n): " install_pyenv
if [[ "$install_pyenv" =~ ^[Yy]$ ]]; then
  brew install pyenv
  grep -q 'pyenv init' "$HOME/.zshrc" || cat >> "$HOME/.zshrc" << 'EOF'

# pyenv
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init --path)"
eval "$(pyenv init -)"
EOF
  success "pyenv installed."
fi

read -rp "Install GitHub CLI (gh)? (y/n): " install_gh
if [[ "$install_gh" =~ ^[Yy]$ ]]; then
  brew install gh
  success "GitHub CLI installed."
fi

# =============================================================================
# DONE
# =============================================================================
section "✅ Setup Complete!"

echo -e "${GREEN}${BOLD}All done! Here's what to do next:${NC}\n"
echo -e "  1. ${BOLD}Open iTerm2${NC} (it's now in your Applications folder)"
echo -e "  2. ${BOLD}Set the font${NC}: iTerm2 → Settings → Profiles → Text → MesloLGS Nerd Font"
echo -e "  3. ${BOLD}Set a color scheme${NC}: iTerm2 → Settings → Profiles → Colors → Import from iterm2colorschemes.com"
echo -e "  4. ${BOLD}Configure Powerlevel10k${NC}: run ${CYAN}p10k configure${NC} in iTerm2"
echo -e "  5. ${BOLD}Reload your shell${NC}: run ${CYAN}source ~/.zshrc${NC}\n"
echo -e "${YELLOW}Tip:${NC} Set a global hotkey in iTerm2 → Keys → Hotkey to toggle the terminal from anywhere!\n"
