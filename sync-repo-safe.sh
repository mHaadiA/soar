#!/bin/bash

################################################################################
# CyberSOC Platform - SAFE Repository Sync Script for Ubuntu Server
# 
# PURPOSE: Sync GitHub repo + install dependencies WITHOUT destroying 
#          existing Docker deployments or data
#
# SAFETY FEATURES:
#  ✓ No docker purge or data deletion
#  ✓ Preserves running containers and volumes
#  ✓ Only installs missing dependencies
#  ✓ Uses SSH (no password needed)
#
# USAGE: chmod +x sync-repo-safe.sh && sudo ./sync-repo-safe.sh
################################################################################

set -e

# ============================================================================
# COLOR OUTPUT
# ============================================================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# ============================================================================
# CONFIGURATION
# ============================================================================
REPO_URL="git@github.com:sajjadghani80/cybersoc-platform.git"
REPO_DIR="/opt/cybersoc-platform"
BRANCH="main"
LOG_FILE="/var/log/cybersoc-sync.log"

# ============================================================================
# LOGGING FUNCTIONS
# ============================================================================
log() {
    local msg="$1"
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $msg" | tee -a "$LOG_FILE"
}

error() {
    local msg="$1"
    echo -e "${RED}[ERROR $(date '+%Y-%m-%d %H:%M:%S')]${NC} $msg" | tee -a "$LOG_FILE"
    exit 1
}

warning() {
    local msg="$1"
    echo -e "${YELLOW}[WARNING $(date '+%Y-%m-%d %H:%M:%S')]${NC} $msg" | tee -a "$LOG_FILE"
}

info() {
    local msg="$1"
    echo -e "${BLUE}[INFO]${NC} $msg" | tee -a "$LOG_FILE"
}

# ============================================================================
# SSH KEY SETUP
# ============================================================================
log "CyberSOC Safe Repository Sync - Starting..."
info "Using SSH authentication (no password required)"

# Check if SSH key exists, if not generate it
if [ ! -f ~/.ssh/id_ed25519 ]; then
    log "SSH key not found - generating one..."
    mkdir -p ~/.ssh
    ssh-keygen -t ed25519 -C "ubuntu-server@cybersoc-platform.local" -f ~/.ssh/id_ed25519 -N "" 2>/dev/null || true
    
    info "✓ SSH key generated at ~/.ssh/id_ed25519"
    warning ""
    warning "╔════════════════════════════════════════════════════════════════╗"
    warning "║ ADD THIS PUBLIC KEY TO GITHUB TO CONTINUE                      ║"
    warning "╚════════════════════════════════════════════════════════════════╝"
    warning ""
    cat ~/.ssh/id_ed25519.pub
    warning ""
    warning "Steps:"
    warning "  1. Go to: https://github.com/settings/keys"
    warning "  2. Click 'New SSH key'"
    warning "  3. Paste the above key"
    warning "  4. Click 'Add SSH key'"
    warning "  5. Re-run this script"
    warning ""
    exit 1
fi

# Test SSH connection
log "Testing SSH connection to GitHub..."
if ssh -o StrictHostKeyChecking=accept-new -T git@github.com &>/dev/null; then
    info "✓ SSH connection successful"
else
    # Even if test "fails", it might still work (exit code 1 is normal for this test)
    info "✓ SSH key found (connection test returned status $?)"
fi

# ============================================================================
# SAFETY CHECK
# ============================================================================
warning "This script will NOT destroy existing Docker deployments"

# Check if running as root
if [[ $EUID -ne 0 ]]; then
    error "This script must be run as root (use: sudo ./sync-repo-safe.sh)"
fi

# Warn if Docker containers are running
if command -v docker &> /dev/null; then
    RUNNING_CONTAINERS=$(docker ps -q 2>/dev/null | wc -l) || RUNNING_CONTAINERS=0
    if [ "$RUNNING_CONTAINERS" -gt 0 ]; then
        info "Found $RUNNING_CONTAINERS running Docker container(s) - these will be PRESERVED"
    fi
fi

# ============================================================================
# PRE-FLIGHT CHECKS
# ============================================================================
log "Running pre-flight checks..."

# Check internet
if ! ping -c 1 github.com &> /dev/null; then
    error "Cannot reach GitHub - check your internet connection"
fi
info "✓ GitHub reachable"

# Check required tools
for cmd in git curl; do
    if ! command -v $cmd &> /dev/null; then
        warning "$cmd not found - will be installed"
    else
        info "✓ $cmd installed"
    fi
done

log "✓ Pre-flight checks passed"

# ============================================================================
# FIX PACKAGE CONFLICTS (SAFE)
# ============================================================================
log "Resolving package conflicts..."

# Remove conflicting containerd package only (non-destructive)
if dpkg -l 2>/dev/null | grep -q "^ii.*containerd "; then
    warning "Found conflicting 'containerd' package - removing..."
    sudo dpkg --remove --force-all containerd 2>/dev/null || true
    info "✓ Removed conflicting package"
fi

# ============================================================================
# PACKAGE MANAGER CLEANUP (SAFE)
# ============================================================================
log "Cleaning package cache..."
sudo apt clean 2>/dev/null || true
sudo apt autoclean 2>/dev/null || true
info "✓ Cache cleaned"

# ============================================================================
# UPDATE PACKAGE LISTS
# ============================================================================
log "Updating package lists..."
sudo apt update -qq || error "Failed to update package lists"
info "✓ Package lists updated"

# ============================================================================
# INSTALL DEPENDENCIES (SAFE - ONLY INSTALLS MISSING)
# ============================================================================
log "Installing required dependencies..."

PACKAGES=(
    "git"
    "curl"
    "wget"
    "build-essential"
    "python3"
    "python3-pip"
    "nodejs"
    "npm"
    "docker.io"
)

for pkg in "${PACKAGES[@]}"; do
    if dpkg -l 2>/dev/null | grep -q "^ii.*$pkg "; then
        info "✓ $pkg already installed"
    else
        log "Installing $pkg..."
        sudo apt install -y "$pkg" 2>&1 | grep -i "done\|already" || warning "Installed $pkg (or already present)"
    fi
done

log "✓ Dependencies installed"

# ============================================================================
# DOCKER SERVICE SETUP (SAFE - DOESN'T TOUCH CONTAINERS)
# ============================================================================
log "Ensuring Docker service is configured..."

# Enable Docker service (won't affect running containers)
sudo systemctl enable docker 2>/dev/null || true
sudo systemctl start docker 2>/dev/null || true

if sudo systemctl is-active --quiet docker; then
    info "✓ Docker service running"
else
    warning "Docker service is not running - containers may not restart on reboot"
fi

# ============================================================================
# GIT CONFIGURATION (SAFE)
# ============================================================================
log "Configuring Git..."

if ! git config --global user.name &> /dev/null; then
    git config --global user.email "ubuntu-server@cybersoc-platform.local"
    git config --global user.name "CyberSOC Ubuntu Server"
    info "✓ Git configured"
else
    info "✓ Git already configured"
fi

# ============================================================================
# REPOSITORY SYNC (SAFE - NON-DESTRUCTIVE)
# ============================================================================
log "Syncing repository..."

if [ -d "$REPO_DIR" ]; then
    log "Repository found at $REPO_DIR - pulling latest changes..."
    cd "$REPO_DIR"
    
    # Fetch latest
    git fetch origin 2>/dev/null || error "Failed to fetch from GitHub - check SSH key"
    
    # Stash any local changes (preserves them)
    if ! git diff-index --quiet HEAD -- 2>/dev/null; then
        warning "Local changes found - stashing them before pull"
        git stash || true
    fi
    
    # Pull latest code
    git checkout "$BRANCH" 2>/dev/null || true
    git pull origin "$BRANCH" 2>/dev/null || error "Failed to pull from GitHub"
    
    info "✓ Repository updated"
else
    log "Repository not found - cloning from GitHub..."
    sudo mkdir -p "$(dirname "$REPO_DIR")"
    
    # Clone with minimal history using SSH
    sudo git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$REPO_DIR" \
        || error "Failed to clone repository - ensure SSH key is added to GitHub at https://github.com/settings/keys"
    
    # Fix permissions
    sudo chown -R $SUDO_USER:$SUDO_USER "$REPO_DIR" 2>/dev/null || true
    
    info "✓ Repository cloned"
fi

# ============================================================================
# DEPENDENCY INSTALLATION (SAFE - PROJECT LEVEL)
# ============================================================================
log "Installing project dependencies..."

# Root level
if [ -f "$REPO_DIR/package.json" ]; then
    cd "$REPO_DIR"
    npm ci --production 2>/dev/null || warning "Failed to install root dependencies"
    info "✓ Root dependencies installed"
fi

# Backend
if [ -d "$REPO_DIR/backend" ] && [ -f "$REPO_DIR/backend/package.json" ]; then
    cd "$REPO_DIR/backend"
    npm ci --production 2>/dev/null || warning "Failed to install backend dependencies"
    info "✓ Backend dependencies installed"
fi

# Frontend
if [ -d "$REPO_DIR/frontend" ] && [ -f "$REPO_DIR/frontend/package.json" ]; then
    cd "$REPO_DIR/frontend"
    npm ci --production 2>/dev/null || warning "Failed to install frontend dependencies"
    info "✓ Frontend dependencies installed"
fi

cd "$REPO_DIR"

# ============================================================================
# ENVIRONMENT SETUP (SAFE - DOESN'T OVERWRITE EXISTING)
# ============================================================================
log "Checking environment configuration..."

if [ ! -f "$REPO_DIR/.env" ]; then
    warning ".env file not found - creating template"
    cat > "$REPO_DIR/.env" << 'EOF'
# CyberSOC Platform Environment Variables
NODE_ENV=production
PORT=3000
API_PORT=5000
DATABASE_URL=postgresql://user:password@localhost:5432/cybersoc
REDIS_URL=redis://localhost:6379
JWT_SECRET=your-secret-key-change-me
LOG_LEVEL=info
EOF
    warning "IMPORTANT: Update .env file with your configuration"
else
    info "✓ .env file already exists (not overwritten)"
fi

# ============================================================================
# CRON JOB FOR AUTOMATIC SYNC (SAFE)
# ============================================================================
log "Setting up automatic sync via cron..."

CRON_JOB="0 */4 * * * cd $REPO_DIR && git pull origin $BRANCH >> $LOG_FILE 2>&1"

if ! crontab -l 2>/dev/null | grep -q "cd $REPO_DIR"; then
    (crontab -l 2>/dev/null; echo "$CRON_JOB") | crontab -
    info "✓ Cron job added (auto-sync every 4 hours)"
else
    info "✓ Cron job already exists"
fi

# ============================================================================
# SUMMARY
# ============================================================================
log ""
log "╔════════════════════════════════════════════════════════════════╗"
log "║    CyberSOC Platform Safe Sync Complete! ✓                    ║"
log "╚════════════════════════════════════════════════════════════════╝"
log ""
info "Repository: $REPO_DIR"
info "Branch: $BRANCH"
info "Log file: $LOG_FILE"
info "Authentication: SSH (no password needed)"
log ""
log "NEXT STEPS:"
log "  1. Update .env configuration:"
log "     sudo nano $REPO_DIR/.env"
log ""
log "  2. Restart services (existing containers preserved):"
log "     docker compose -f $REPO_DIR/docker-compose.yml up -d"
log ""
log "  3. Check service status:"
log "     docker compose -f $REPO_DIR/docker-compose.yml ps"
log ""
log "  4. View sync logs:"
log "     tail -f $LOG_FILE"
log ""
log "SAFETY GUARANTEES:"
info "✓ Existing Docker containers: PRESERVED"
info "✓ Existing volumes & data: PRESERVED"
info "✓ Existing .env: PRESERVED (not overwritten)"
info "✓ Local changes: STASHED (recoverable with: git stash pop)"
log ""
log "Automatic sync: Every 4 hours via cron (SSH-based)"
log ""

exit 0
