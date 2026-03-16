#!/bin/bash
# =============================================================================
# setup.sh — Dev Environment Bootstrap
# Author: your name here
# Repo:   github.com/yourusername/dotfiles
#
# What it does:
#   1. Installs all core packages (git, python3, tmux, build tools...)
#   2. Configures dotfiles (.bashrc aliases, prompt, .gitconfig, .tmux.conf)
#   3. Generates SSH key and shows you what to paste into GitHub
#   4. Installs global Python tools
#   5. Creates ~/bin with personal commands (new-project, serve)
#
# How to run on a fresh machine:
#   bash <(curl -s https://raw.githubusercontent.com/yourusername/dotfiles/main/setup.sh)
#
# Or locally:
#   bash setup.sh
# =============================================================================

set -euo pipefail
# set -e  → exit immediately if any command returns non-zero exit code
# set -u  → treat unset variables as errors
# set -o pipefail → if any command in a pipe fails, the whole pipe fails

# =============================================================================
# COLORS & LOGGING
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
RESET='\033[0m'

info()    { echo -e "\n${BLUE}${BOLD}▶ $1${RESET}"; }
success() { echo -e "  ${GREEN}✓ $1${RESET}"; }
warning() { echo -e "  ${YELLOW}! $1${RESET}"; }
error()   { echo -e "  ${RED}✗ $1${RESET}"; exit 1; }
step()    { echo -e "  ${RESET}→ $1"; }

START_TIME=$(date +%s)

echo -e "${BOLD}"
echo "  ╔═══════════════════════════════════════════╗"
echo "  ║   Dev Environment Setup                   ║"
echo "  ║   $(date '+%Y-%m-%d %H:%M')                        ║"
echo "  ╚═══════════════════════════════════════════╝"
echo -e "${RESET}"

# =============================================================================
# SECTION 1 — DETECT ENVIRONMENT
# =============================================================================
# uname -s returns the OS kernel name: Linux, Darwin (macOS), etc.
# uname -m returns the CPU architecture: x86_64, arm64, etc.
# /proc/version is a kernel-exposed file — on WSL2 it contains "microsoft"
# =============================================================================

info "Detecting environment"

OS=$(uname -s)
ARCH=$(uname -m)
IS_WSL=false
IS_MAC=false

if grep -qi microsoft /proc/version 2>/dev/null; then
    IS_WSL=true
    step "WSL2 on Windows detected"
elif [ "$OS" = "Darwin" ]; then
    IS_MAC=true
    step "macOS detected"
else
    step "Native Linux detected"
fi

step "OS: $OS | Architecture: $ARCH"
success "Environment detected"

# =============================================================================
# SECTION 2 — INSTALL PACKAGES
# =============================================================================
# apt is Ubuntu/Debian's package manager.
# dpkg -l checks if a package is already installed.
# -qq flag makes apt extra quiet — we do our own logging.
# The PACKAGES array uses bash array syntax: NAME=(item1 item2 item3)
# "${PACKAGES[@]}" expands every element, quoted individually.
# =============================================================================

info "Installing system packages"

install_if_missing() {
    local pkg=$1
    if dpkg -l "$pkg" &>/dev/null; then
        step "$pkg already installed"
    else
        step "Installing $pkg..."
        sudo apt install -y "$pkg" -qq \
            && success "$pkg installed" \
            || error "Failed to install $pkg — check your internet connection"
    fi
}

step "Updating package list..."
sudo apt update -qq

PACKAGES=(
    git               # version control — you'll use this every single day
    curl              # transfer data from URLs
    wget              # download files
    build-essential   # gcc, g++, make — needed to compile C/C++ code
    python3           # Python 3 interpreter
    python3-pip       # Python package installer
    python3-venv      # Python virtual environments
    tree              # show directory structure as a tree
    htop              # interactive process viewer (better than ps aux)
    tmux              # terminal multiplexer — keep sessions alive on servers
    jq                # parse and manipulate JSON from command line
    unzip             # extract .zip files
    openssh-client    # ssh and scp commands
    minicom           # serial port monitor — for UART/hardware communication
    screen            # another terminal multiplexer, also used for serial ports
)

for pkg in "${PACKAGES[@]}"; do
    install_if_missing "$pkg"
done

success "All packages installed"

# =============================================================================
# SECTION 3 — DOTFILES
# =============================================================================
# Dotfiles are config files beginning with . that programs read on startup.
# .bashrc is sourced every time you open a new terminal.
# .gitconfig is read by git for all operations.
# .tmux.conf is read by tmux when it starts.
#
# append_if_missing is an idempotent helper — "idempotent" means you can
# run this script 10 times and get the same result as running it once.
# It checks if the line already exists before adding it.
# =============================================================================

info "Configuring dotfiles"

BASHRC="$HOME/.bashrc"

append_if_missing() {
    local line="$1"
    local file="$2"
    # grep -qF: q=quiet (no output), F=fixed string (not regex)
    if ! grep -qF "$line" "$file" 2>/dev/null; then
        echo "$line" >> "$file"
        step "Added to $(basename $file): $line"
    else
        step "Already present: $line"
    fi
}

# ── PATH additions ─────────────────────────────────────────────────────────
# ~/bin      → your personal scripts (new-project, serve, etc.)
# ~/.local/bin → where pip installs global Python tools
append_if_missing 'export PATH="$HOME/bin:$HOME/.local/bin:$PATH"' "$BASHRC"

# ── Environment variables ──────────────────────────────────────────────────
append_if_missing 'export EDITOR=nano'                "$BASHRC"  # default text editor
append_if_missing 'export PYTHONDONTWRITEBYTECODE=1'  "$BASHRC"  # stop Python creating .pyc files
append_if_missing 'export PYTHONUNBUFFERED=1'         "$BASHRC"  # print output immediately, no buffering

# ── History settings ───────────────────────────────────────────────────────
append_if_missing 'export HISTSIZE=10000'             "$BASHRC"  # remember 10000 commands
append_if_missing 'export HISTFILESIZE=20000'         "$BASHRC"  # save 20000 to disk
append_if_missing 'export HISTCONTROL=ignoredups'     "$BASHRC"  # skip duplicate entries

# ── Aliases ────────────────────────────────────────────────────────────────
# Aliases are short names for longer commands.
# They're expanded by bash before running — purely text substitution.
append_if_missing "alias ll='ls -lahF --color=auto'"  "$BASHRC"  # detailed list with hidden files
append_if_missing "alias la='ls -A --color=auto'"     "$BASHRC"  # show hidden files
append_if_missing "alias ..='cd ..'"                  "$BASHRC"  # go up one dir
append_if_missing "alias ...='cd ../..'"              "$BASHRC"  # go up two dirs
append_if_missing "alias gs='git status'"             "$BASHRC"  # git shorthand
append_if_missing "alias gd='git diff'"               "$BASHRC"
append_if_missing "alias gl='git log --oneline -10'"  "$BASHRC"  # last 10 commits
append_if_missing "alias ga='git add -p'"             "$BASHRC"  # interactive staging
append_if_missing "alias python='python3'"            "$BASHRC"  # always use python3
append_if_missing "alias pip='pip3'"                  "$BASHRC"
append_if_missing "alias activate='source venv/bin/activate'"  "$BASHRC"  # shortcut for venv

# ── Git-aware prompt ───────────────────────────────────────────────────────
# PS1 is the variable bash reads to know what to print as the prompt.
# The parse_git_branch function reads the current git branch.
# \[ and \] around escape codes tell bash not to count them as characters
# (fixes line-wrapping bugs with long commands).
append_if_missing 'parse_git_branch() { git branch 2>/dev/null | sed -n "/\* /s///p"; }' "$BASHRC"
append_if_missing 'export PS1="\[\033[32m\]\u@\h\[\033[00m\]:\[\033[34m\]\w\[\033[33m\]\$(parse_git_branch)\[\033[00m\]\$ "' "$BASHRC"

# ── .gitconfig ────────────────────────────────────────────────────────────
# git config --global writes to ~/.gitconfig
# These settings apply to every git repo on this machine.
if [ ! -f "$HOME/.gitconfig" ]; then
    echo ""
    echo -e "  ${YELLOW}Git needs your name and email for commit history:${RESET}"
    read -rp "  Your full name: " GIT_NAME
    read -rp "  Your email:     " GIT_EMAIL

    git config --global user.name         "$GIT_NAME"
    git config --global user.email        "$GIT_EMAIL"
    git config --global core.editor       "nano"       # editor for commit messages
    git config --global init.defaultBranch "main"      # new repos start on 'main'
    git config --global pull.rebase       false        # merge on pull, not rebase
    git config --global color.ui          auto         # colored git output
    git config --global core.autocrlf     false        # don't mangle line endings (WSL)

    success "Git configured as $GIT_NAME <$GIT_EMAIL>"
else
    step ".gitconfig already exists — skipping"
fi

# ── .tmux.conf ────────────────────────────────────────────────────────────
# tmux is a terminal multiplexer.
# It lets you have multiple terminals in one window, and keep sessions
# alive on remote servers after you disconnect.
# The << 'EOF' syntax is a heredoc — writes everything until EOF to the file.
# Single quotes around 'EOF' mean $ signs inside are NOT expanded.
TMUX_CONF="$HOME/.tmux.conf"
if [ ! -f "$TMUX_CONF" ]; then
    cat > "$TMUX_CONF" << 'EOF'
# Change prefix from Ctrl+B to Ctrl+A (easier to reach)
unbind C-b
set-option -g prefix C-a
bind-key C-a send-prefix

# Intuitive split commands
bind | split-window -h   # | for vertical split
bind - split-window -v   # - for horizontal split
unbind '"'
unbind %

# Navigate panes with hjkl (vim-style)
bind h select-pane -L
bind j select-pane -D
bind k select-pane -U
bind l select-pane -R

# Mouse support — click to switch panes
set -g mouse on

# Start numbering from 1 (0 is far from other numbers on keyboard)
set -g base-index 1
set -g pane-base-index 1

# Increase history limit
set -g history-limit 10000

# Status bar
set -g status-bg black
set -g status-fg white
set -g status-left  "[#S] "
set -g status-right '%Y-%m-%d %H:%M'
EOF
    success ".tmux.conf configured"
else
    step ".tmux.conf already exists — skipping"
fi

success "Dotfiles configured"

# =============================================================================
# SECTION 4 — SSH KEYS
# =============================================================================
# SSH authentication uses public-key cryptography:
#   - Private key (~/.ssh/id_ed25519): stays on YOUR machine. Never share it.
#   - Public key (~/.ssh/id_ed25519.pub): goes on servers/GitHub.
#
# When you connect, the server encrypts a challenge with your public key.
# Only your private key can decrypt it. No password ever crosses the network.
#
# ed25519 is the modern algorithm — smaller, faster, more secure than RSA.
#
# PERMISSIONS ARE MANDATORY — SSH refuses to work if they're wrong:
#   ~/.ssh/          must be 700 (only you can read/write/enter)
#   id_ed25519       must be 600 (only you can read/write)
#   id_ed25519.pub   644 is fine (others can read the public key)
# =============================================================================

info "Setting up SSH"

SSH_DIR="$HOME/.ssh"
KEY_PATH="$SSH_DIR/id_ed25519"

# Create .ssh dir with correct permissions
mkdir -p "$SSH_DIR"
chmod 700 "$SSH_DIR"

if [ -f "$KEY_PATH" ]; then
    step "SSH key already exists — skipping generation"
else
    echo ""
    read -rp "  Email for SSH key label: " SSH_EMAIL

    # -t ed25519   : key type
    # -C           : comment (just a label, usually your email)
    # -N ""        : no passphrase (for automation; add one if you want security)
    # -f           : where to save the key
    ssh-keygen -t ed25519 -C "$SSH_EMAIL" -N "" -f "$KEY_PATH"

    success "SSH key generated"
fi

# Enforce permissions regardless of how the key was created
chmod 600 "$KEY_PATH"
chmod 644 "${KEY_PATH}.pub"

echo ""
echo -e "  ${BOLD}╔── Your public key — add this to GitHub ───────────────────╗${RESET}"
echo -e "  ${GREEN}$(cat "${KEY_PATH}.pub")${RESET}"
echo -e "  ${BOLD}╚────────────────────────────────────────────────────────────╝${RESET}"
echo ""
echo "  How to add it to GitHub:"
echo "  1. Copy the green line above"
echo "  2. Go to github.com/settings/keys"
echo "  3. Click 'New SSH key'"
echo "  4. Paste and save"
echo ""
echo "  Test it worked: ssh -T git@github.com"
echo ""

success "SSH configured"

# =============================================================================
# SECTION 5 — PYTHON GLOBAL TOOLS
# =============================================================================
# We install tools globally (not in a venv) because these are dev utilities
# used across all projects, not project dependencies.
#
# pip show checks if a package is already installed before installing.
# --quiet suppresses the noisy pip output.
# =============================================================================

info "Setting up Python tools"

step "Upgrading pip..."
python3 -m pip install --upgrade pip --quiet

PYTHON_TOOLS=(
    virtualenv   # create isolated Python environments per project
    ipython      # a much better Python interactive shell
    black        # auto-format your Python code
    httpie       # human-friendly curl (test APIs from terminal)
    rich         # make terminal output beautiful (useful in your own scripts)
)

for tool in "${PYTHON_TOOLS[@]}"; do
    if python3 -m pip show "$tool" &>/dev/null; then
        step "$tool already installed"
    else
        step "Installing $tool..."
        pip3 install "$tool" --quiet && success "$tool installed"
    fi
done

success "Python tools ready"

# =============================================================================
# SECTION 6 — PERSONAL COMMANDS IN ~/bin
# =============================================================================
# Any executable in ~/bin is available as a command anywhere on your machine
# because we added ~/bin to $PATH in .bashrc above.
#
# Each command is written as its own small script.
# cat > file << 'EOF' ... EOF writes a heredoc to a file.
# chmod +x makes it executable.
# =============================================================================

info "Installing personal commands"

mkdir -p "$HOME/bin"

# ── new-project ─────────────────────────────────────────────────────────────
# Creates a fully structured AI/hardware project with one command.
# Usage: new-project gesture_classifier
cat > "$HOME/bin/new-project" << 'EOF'
#!/bin/bash
# new-project <name>
# Creates a structured project with git, venv, and standard directories.

set -euo pipefail

NAME=$1
[ -z "${NAME:-}" ] && echo "Usage: new-project <project-name>" && exit 1

BASE="$HOME/projects/$NAME"

echo "→ Creating project: $NAME"
mkdir -p "$BASE"/{src,data/raw,data/processed,models,notebooks,docs}
cd "$BASE"

# Initialize git
git init -q

# Create Python virtual environment
python3 -m venv venv
source venv/bin/activate

# Write README
cat > README.md << MDEOF
# $NAME

Created: $(date)

## Setup
\`\`\`bash
cd $NAME
source venv/bin/activate
pip install -r requirements.txt
\`\`\`

## Structure
\`\`\`
src/        → source code
data/raw/   → raw input data (not committed to git)
data/processed/ → cleaned data
models/     → saved model weights
notebooks/  → Jupyter notebooks
docs/       → notes and documentation
\`\`\`
MDEOF

# Write .gitignore
cat > .gitignore << GEOF
venv/
__pycache__/
*.pyc
*.egg-info/
.env
.DS_Store
data/raw/*
models/*.pt
models/*.bin
*.log
.ipynb_checkpoints/
GEOF

# Write starter requirements
cat > requirements.txt << REOF
numpy
matplotlib
ipython
REOF

pip install -q -r requirements.txt

# Initial commit
git add .
git commit -q -m "initial project structure"

echo ""
echo "✓ Project '$NAME' ready"
echo ""
echo "  cd ~/projects/$NAME"
echo "  source venv/bin/activate"
echo ""
EOF
chmod +x "$HOME/bin/new-project"
success "new-project installed"

# ── serve ────────────────────────────────────────────────────────────────────
# Instantly serve the current directory over HTTP.
# Useful for testing HTML files or sharing files on a local network.
# Usage: serve        (port 8000)
#        serve 9000   (custom port)
cat > "$HOME/bin/serve" << 'EOF'
#!/bin/bash
PORT=${1:-8000}
echo "Serving $(pwd)"
echo "URL: http://localhost:$PORT"
echo "Ctrl+C to stop"
python3 -m http.server "$PORT"
EOF
chmod +x "$HOME/bin/serve"
success "serve installed"

# ── sysinfo ──────────────────────────────────────────────────────────────────
# Quick system snapshot. Useful when SSHing into an unfamiliar server.
# Usage: sysinfo
cat > "$HOME/bin/sysinfo" << 'EOF'
#!/bin/bash
echo ""
echo "  ── System Info ──────────────────────────────────"
echo "  Host:     $(hostname)"
echo "  OS:       $(uname -sr)"
echo "  CPU:      $(grep 'model name' /proc/cpuinfo | head -1 | cut -d: -f2 | xargs)"
echo "  Cores:    $(nproc)"
echo "  RAM:      $(free -h | awk '/^Mem:/{print $2}') total, $(free -h | awk '/^Mem:/{print $7}') available"
echo "  Disk:     $(df -h / | awk 'NR==2{print $4}') free on /"
echo "  Python:   $(python3 --version 2>&1)"
echo "  Git:      $(git --version)"
echo "  IP:       $(hostname -I | awk '{print $1}')"
echo "  Uptime:   $(uptime -p)"
echo ""
EOF
chmod +x "$HOME/bin/sysinfo"
success "sysinfo installed"

# ── ports ────────────────────────────────────────────────────────────────────
# Show what's listening on which ports.
# Useful when a server says "port already in use".
# Usage: ports
cat > "$HOME/bin/ports" << 'EOF'
#!/bin/bash
echo ""
echo "  Listening ports:"
ss -tlnp | awk 'NR>1 {print "  " $4 "\t" $6}' | column -t
echo ""
EOF
chmod +x "$HOME/bin/ports"
success "ports installed"

# ── flash ────────────────────────────────────────────────────────────────────
# Compile and flash code to an Arduino.
# Requires arduino-cli to be installed separately.
# Usage: flash MySketch /dev/ttyUSB0
cat > "$HOME/bin/flash" << 'EOF'
#!/bin/bash
# flash <sketch_dir> [port]
# Compiles and uploads an Arduino sketch, then opens serial monitor.
# Requires: arduino-cli (install from arduino.cc/pro/cli)

set -euo pipefail

SKETCH=${1:?"Usage: flash <sketch_dir> [port]"}
PORT=${2:-/dev/ttyUSB0}
BOARD=${BOARD:-arduino:avr:uno}   # override with: BOARD=arduino:avr:nano flash ...

echo "→ Compiling $SKETCH for $BOARD..."
arduino-cli compile --fqbn "$BOARD" "$SKETCH"

echo "→ Uploading to $PORT..."
arduino-cli upload -p "$PORT" --fqbn "$BOARD" "$SKETCH"

echo "→ Opening serial monitor (Ctrl+A then K to exit)..."
screen "$PORT" 115200
EOF
chmod +x "$HOME/bin/flash"
success "flash installed"

success "All personal commands installed"

# =============================================================================
# SECTION 7 — WSL2-SPECIFIC SETUP
# =============================================================================
# On WSL2, a few extra things make life better:
#   - Disable the beep (it goes through to Windows speakers)
#   - Set up usbipd instructions for connecting physical USB devices
# =============================================================================

if [ "$IS_WSL" = true ]; then
    info "Applying WSL2-specific settings"

    # Disable terminal bell
    append_if_missing "set bell-style none" "$HOME/.inputrc"
    success "Terminal bell disabled"

    # Reminder about USB access
    echo ""
    echo -e "  ${YELLOW}WSL2 + USB devices (for hardware work):${RESET}"
    echo "  To connect a physical USB device (Arduino, ESP32, etc.) to WSL2:"
    echo "  1. In Windows PowerShell (as Admin):"
    echo "     winget install usbipd"
    echo "     usbipd list"
    echo "     usbipd bind --busid <ID>"
    echo "     usbipd attach --wsl --busid <ID>"
    echo "  2. Back in WSL2, your device appears as /dev/ttyUSB0 or /dev/ttyACM0"
    echo ""
fi

# =============================================================================
# SECTION 8 — PROJECT DIRECTORY
# =============================================================================

info "Creating project structure"

mkdir -p "$HOME/projects"
mkdir -p "$HOME/bin"

success "~/projects and ~/bin ready"

# =============================================================================
# SECTION 9 — RELOAD + FINAL SUMMARY
# =============================================================================
# source ~/.bashrc reloads your shell config in the current session.
# The '|| true' prevents the script from failing if .bashrc has
# interactive-only code (some lines only work in a real terminal, not a script).
# =============================================================================

info "Reloading shell configuration"
# shellcheck source=/dev/null
source "$HOME/.bashrc" 2>/dev/null || true
success "Shell reloaded — new aliases and PATH are active"

END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))   # $(( )) is bash arithmetic

echo ""
echo -e "${GREEN}${BOLD}╔═══════════════════════════════════════════════╗${RESET}"
echo -e "${GREEN}${BOLD}║  Setup complete in ${ELAPSED}s                        ║${RESET}"
echo -e "${GREEN}${BOLD}╚═══════════════════════════════════════════════╝${RESET}"
echo ""
echo -e "  ${BOLD}What was installed:${RESET}"
echo "  ✓ Packages       — git, python3, tmux, build-essential, jq..."
echo "  ✓ .bashrc        — aliases, PATH, git prompt"
echo "  ✓ .gitconfig     — your name and email"
echo "  ✓ .tmux.conf     — better keybindings, mouse support"
echo "  ✓ SSH key        — ~/.ssh/id_ed25519 (add .pub to GitHub)"
echo "  ✓ Python tools   — ipython, black, httpie, rich"
echo "  ✓ new-project    — scaffolds a project instantly"
echo "  ✓ serve          — HTTP server for current directory"
echo "  ✓ sysinfo        — quick system snapshot"
echo "  ✓ ports          — see what's listening where"
echo "  ✓ flash          — compile + upload Arduino sketches"
echo ""
echo -e "  ${BOLD}Do these right now:${RESET}"
echo ""
echo "  1. source ~/.bashrc"
echo "     (makes aliases available in your current terminal)"
echo ""
echo "  2. Add your SSH key to GitHub"
echo "     github.com/settings/keys → New SSH key → paste your public key"
echo ""
echo "  3. Test the connection"
echo "     ssh -T git@github.com"
echo ""
echo "  4. Make your first project"
echo "     new-project my_first_ai_project"
echo ""
echo -e "  ${BOLD}Push this script to GitHub so any machine can use it:${RESET}"
echo ""
echo "  cd ~/dotfiles"
echo "  git init && git add setup.sh && git commit -m 'dev setup'"
echo "  gh repo create dotfiles --public --source=. --push"
echo "     (or create manually on github.com, then git remote add + push)"
echo ""
echo "  Then on any fresh machine ever:"
echo "  bash <(curl -s https://raw.githubusercontent.com/yourusername/dotfiles/main/setup.sh)"
echo ""
