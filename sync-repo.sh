#!/bin/bash

# CyberSOC Platform - GitHub Sync Script for Ubuntu Server
# Usage: chmod +x sync-repo.sh && ./sync-repo.sh

set -e  # Exit on error

# ============================================================================
# CONFIGURATION
# ============================================================================
REPO_URL="https://github.com/sajjadghani80/cybersoc-platform.git"
REPO_DIR="/opt/cybersoc-platform"
BRANCH="main"
LOG_FILE="/var/log/cybersoc-sync.log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# ============================================================================
# FUNCTIONS
# ============================================================================
log() {
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
    exit 1
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

# ============================================================================
# PRE-FLIGHT CHECKS
# ============================================================================
log "Starting CyberSOC repository sync..."

# Check if running as root
if [[ $EUID -ne 0 ]]; then
    error "This script must be run as root"
fi

# Check internet connectivity
if ! ping -c 1 github.com &> /dev/null; then
    error "No internet connection - cannot reach GitHub"
fi

# Check required tools
for cmd in git curl; do
    if ! command -v $cmd &> /dev/null; then
        error "$cmd is not installed. Install it with: sudo apt-get install $cmd"
    fi
done

log "✓ Pre-flight checks passed"

# ============================================================================
# SYSTEM SETUP
# ============================================================================
log "Setting up system dependencies..."

# Update package manager
apt-get update -qq

# Install required packages
apt-get install -y -qq \
    git \
    curl \
    wget \
    build-essential \
    python3 \
    python3-pip \
    nodejs \
    npm \
    docker.io \
    docker-compose

log "✓ System dependencies installed"

# ============================================================================
# GIT SETUP
# ============================================================================
# Configure git
if ! git config --global user.name &> /dev/null; then
    log "Configuring Git..."
    git config --global user.email "ubuntu-server@cybersoc-platform.local"
    git config --global user.name "CyberSOC Ubuntu Server"
fi

# ============================================================================
# REPOSITORY SETUP
# ============================================================================
if [ -d "$REPO_DIR" ]; then
    log "Repository already exists at $REPO_DIR, updating..."
    cd "$REPO_DIR"
    git fetch origin
    git checkout "$BRANCH"
    git pull origin "$BRANCH"
else
    log "Cloning repository..."
    mkdir -p $(dirname "$REPO_DIR")
    git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$REPO_DIR"
    cd "$REPO_DIR"
fi

log "✓ Repository synced to $REPO_DIR"

# ============================================================================
# DEPENDENCY INSTALLATION
# ============================================================================
log "Installing project dependencies..."

# Install root dependencies
if [ -f "package.json" ]; then
    npm ci --production
    log "✓ Root dependencies installed"
fi

# Install backend dependencies
if [ -d "backend" ] && [ -f "backend/package.json" ]; then
    cd "$REPO_DIR/backend"
    npm ci --production
    log "✓ Backend dependencies installed"
fi

# Install frontend dependencies
if [ -d "frontend" ] && [ -f "frontend/package.json" ]; then
    cd "$REPO_DIR/frontend"
    npm ci --production
    log "✓ Frontend dependencies installed"
fi

cd "$REPO_DIR"

# ============================================================================
# ENVIRONMENT SETUP
# ============================================================================
log "Setting up environment..."

# Create .env if it doesn't exist
if [ ! -f ".env" ]; then
    warning ".env file not found - creating template"
    cat > .env << 'EOF'
# CyberSOC Platform Environment Variables
NODE_ENV=production
PORT=3000
API_PORT=5000
DATABASE_URL=postgresql://user:password@localhost:5432/cybersoc
REDIS_URL=redis://localhost:6379
JWT_SECRET=your-secret-key-change-me
LOG_LEVEL=info
EOF
    warning "Please update .env file with your configuration"
fi

log "✓ Environment configured"

# ============================================================================
# DOCKER SETUP
# ============================================================================
log "Configuring Docker..."

# Enable Docker service
systemctl enable docker
systemctl start docker || warning "Could not start Docker service"

# Add current user to docker group (for future non-root execution)
usermod -aG docker ubuntu 2>/dev/null || true

log "✓ Docker configured"

# ============================================================================
# CRON JOB FOR AUTOMATIC SYNC
# ============================================================================
log "Setting up automatic sync via cron..."

CRON_JOB="0 */4 * * * cd $REPO_DIR && git pull origin $BRANCH >> $LOG_FILE 2>&1"

# Check if cron job already exists
if ! crontab -l 2>/dev/null | grep -q "cd $REPO_DIR"; then
    (crontab -l 2>/dev/null; echo "$CRON_JOB") | crontab -
    log "✓ Cron job added (syncs every 4 hours)"
else
    log "✓ Cron job already exists"
fi

# ============================================================================
# STARTUP SUMMARY
# ============================================================================
log ""
log "╔════════════════════════════════════════════════════════════════╗"
log "║           CyberSOC Platform Sync Complete! ✓                  ║"
log "╚════════════════════════════════════════════════════════════════╝"
log ""
log "Repository Location: $REPO_DIR"
log "Branch: $BRANCH"
log "Log File: $LOG_FILE"
log ""
log "Next steps:"
log "  1. Update .env file: nano $REPO_DIR/.env"
log "  2. Start services: docker compose -f $REPO_DIR/docker-compose.yml up -d"
log "  3. View logs: tail -f $LOG_FILE"
log ""
log "Automatic sync: Every 4 hours via cron"
log ""
