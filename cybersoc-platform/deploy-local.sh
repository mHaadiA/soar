#!/bin/bash

###############################################################################
# Local UI Deployment Script
# 
# Designed for local server execution (non-root or sudo).
# Automatically detects the current working directory.
#
# Usage: ./deploy-local.sh [--branch <branch-name>] [--clean] [--no-nginx]
###############################################################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
# Detect current directory automatically
WORK_DIR="$(pwd)"
BRANCH="main"
CLEAN_BUILD=false
SKIP_NGINX=false
LOG_FILE="${WORK_DIR}/deploy-local-$(date +%Y%m%d-%H%M%S).log"
NODE_VERSION="20.x"

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --branch)
            BRANCH="$2"
            shift 2
            ;;
        --clean)
            CLEAN_BUILD=true
            shift
            ;;
        --no-nginx)
            SKIP_NGINX=true
            shift
            ;;
        --help)
            echo "Usage: $0 [--branch <branch-name>] [--clean] [--no-nginx]"
            echo ""
            echo "Options:"
            echo "  --branch <name>   Git branch to pull (default: main)"
            echo "  --clean           Remove node_modules and dist before building"
            echo "  --no-nginx        Skip Nginx configuration/deployment"
            echo "  --help            Show this help message"
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            exit 1
            ;;
    esac
done

# Logging function
log() {
    local level=$1
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${timestamp} [${level}] ${message}" | tee -a "$LOG_FILE"
}

info() { log "INFO" "${BLUE}$*${NC}"; }
success() { log "SUCCESS" "${GREEN}$*${NC}"; }
warn() { log "WARN" "${YELLOW}$*${NC}"; }
error() { log "ERROR" "${RED}$*${NC}"; }

# Check permissions
check_permissions() {
    info "Checking permissions in: $WORK_DIR"
    if [ ! -w "$WORK_DIR" ]; then
        error "No write permission in $WORK_DIR. Please run with sudo or fix permissions."
        exit 1
    fi
    success "Permissions check passed."
}

# Check system requirements
check_requirements() {
    info "Checking system requirements..."
    
    # Check OS
    if [ ! -f /etc/os-release ]; then
        error "Cannot detect OS. This script is designed for Ubuntu/Debian."
        exit 1
    fi
    
    source /etc/os-release
    if [[ ! "$ID" =~ ^(ubuntu|debian)$ ]]; then
        warn "OS detected: $ID. This script is optimized for Ubuntu/Debian."
    fi
    
    # Check memory (minimum 2GB recommended)
    MEM_AVAILABLE=$(free -m | awk '/^Mem:/{print $7}')
    if [ "$MEM_AVAILABLE" -lt 1500 ]; then
        warn "Low memory available: ${MEM_AVAILABLE}MB. Build may fail."
    else
        success "Memory check passed: ${MEM_AVAILABLE}MB available."
    fi
    
    # Check disk space (minimum 5GB recommended)
    DISK_AVAILABLE=$(df -m "$WORK_DIR" | tail -1 | awk '{print $4}')
    if [ "$DISK_AVAILABLE" -lt 4000 ]; then
        warn "Low disk space: ${DISK_AVAILABLE}MB available."
    else
        success "Disk space check passed: ${DISK_AVAILABLE}MB available."
    fi
}

# Install or verify Node.js
setup_nodejs() {
    info "Setting up Node.js ${NODE_VERSION}..."
    
    if command -v node &> /dev/null; then
        CURRENT_VERSION=$(node -v | cut -d'v' -f2 | cut -d'.' -f1)
        if [ "$CURRENT_VERSION" -ge 18 ]; then
            success "Node.js v$(node -v) is already installed."
            return 0
        else
            warn "Node.js version $(node -v) is too old. Upgrading to ${NODE_VERSION}..."
        fi
    else
        info "Node.js not found. Installing..."
    fi
    
    # Requires sudo for installation
    if [ "$EUID" -ne 0 ]; then
        echo "Password required to install Node.js..."
        sudo curl -fsSL https://deb.nodesource.com/setup_${NODE_VERSION} | bash -
        sudo apt-get update -qq
        sudo apt-get install -y -qq nodejs
    else
        curl -fsSL https://deb.nodesource.com/setup_${NODE_VERSION} | bash -
        apt-get update -qq
        apt-get install -y -qq nodejs
    fi
    
    if command -v node &> /dev/null; then
        success "Node.js v$(node -v) installed successfully."
        success "npm v$(npm -v) installed successfully."
    else
        error "Failed to install Node.js."
        exit 1
    fi
}

# Update repository
update_repo() {
    info "Updating repository from branch: ${BRANCH}..."
    
    cd "$WORK_DIR"
    
    # Check if it's a git repository
    if [ ! -d ".git" ]; then
        error "Not a git repository: $WORK_DIR"
        exit 1
    fi
    
    # Configure pull strategy to avoid divergence errors if possible
    # Note: If divergent, user must manually reset as advised in previous steps
    git config pull.rebase false 2>/dev/null || true
    
    git fetch origin
    git checkout "$BRANCH"
    
    # Try pull, if it fails due to divergence, warn user
    if ! git pull origin "$BRANCH"; then
        error "Git pull failed. Your branch has diverged."
        error "Run these commands to fix:"
        error "  git fetch origin"
        error "  git reset --hard origin/$BRANCH"
        error "Then re-run this script."
        exit 1
    fi
    
    success "Repository updated successfully from branch: ${BRANCH}"
}

# Clean build artifacts
clean_build() {
    if [ "$CLEAN_BUILD" = true ]; then
        info "Performing clean build..."
        
        # Remove node_modules directories
        find "$WORK_DIR" -type d -name "node_modules" -exec rm -rf {} + 2>/dev/null || true
        
        # Remove dist directories
        find "$WORK_DIR" -type d -name "dist" -exec rm -rf {} + 2>/dev/null || true
        
        # Remove build directories
        find "$WORK_DIR" -type d -name "build" -exec rm -rf {} + 2>/dev/null || true
        
        success "Cleaned build artifacts."
    fi
}

# Install dependencies
install_dependencies() {
    info "Installing dependencies..."
    
    cd "$WORK_DIR"
    
    # Install root dependencies
    if [ -f "package.json" ]; then
        npm install --legacy-peer-deps
        success "Root dependencies installed."
    fi
    
    # Install SOC Command Center dependencies if exists
    if [ -d "soc-command-center" ] && [ -f "soc-command-center/package.json" ]; then
        cd soc-command-center
        npm install --legacy-peer-deps
        cd ..
        success "SOC Command Center dependencies installed."
    fi
    
    success "All dependencies installed."
}

# Build the UI
build_ui() {
    info "Building UI (production mode)..."
    
    cd "$WORK_DIR"
    
    # Build root project
    if [ -f "package.json" ] && grep -q '"build"' package.json; then
        npm run build
        success "Main workspace built successfully."
    else
        warn "No build script found in root package.json, skipping."
    fi
    
    # Build SOC Command Center if exists
    if [ -d "soc-command-center" ] && [ -f "soc-command-center/package.json" ]; then
        cd soc-command-center
        if grep -q '"build"' package.json; then
            npm run build
            cd ..
            success "SOC Command Center built successfully."
        else
            cd ..
            warn "No build script found in soc-command-center/package.json."
        fi
    fi
    
    # Verify build output
    if [ -d "dist" ]; then
        success "Build output found in: $WORK_DIR/dist"
        ls -la dist/
    else
        warn "No dist directory found. Build may have failed or output to different location."
    fi
}

# Setup Nginx
setup_nginx() {
    if [ "$SKIP_NGINX" = true ]; then
        info "Skipping Nginx setup as requested."
        return 0
    fi
    
    info "Setting up Nginx..."
    
    # Check if Nginx is installed
    if ! command -v nginx &> /dev/null; then
        info "Nginx not found. Installing..."
        if [ "$EUID" -ne 0 ]; then
            sudo apt-get update -qq
            sudo apt-get install -y -qq nginx
        else
            apt-get update -qq
            apt-get install -y -qq nginx
        fi
        success "Nginx installed successfully."
    else
        success "Nginx is already installed."
    fi
    
    # Create Nginx configuration
    NGINX_CONF="/etc/nginx/sites-available/workspace-ui"
    NGINX_LINK="/etc/nginx/sites-enabled/workspace-ui"
    
    # Only proceed with config if running as root/sudo
    if [ "$EUID" -ne 0 ]; then
        warn "Not running as root. Skipping Nginx configuration steps."
        warn "Please manually configure Nginx or re-run with sudo."
        info "You can serve the 'dist' folder using: npx serve dist"
        return 0
    fi

    cat > "$NGINX_CONF" << 'EOF'
server {
    listen 80;
    server_name _;
    
    root /workspace/dist;
    index index.html;
    
    location / {
        try_files $uri $uri/ /index.html;
    }
    
    location /assets {
        expires 30d;
        add_header Cache-Control "public, immutable";
    }
    
    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }
    
    # Gzip compression
    gzip on;
    gzip_vary on;
    gzip_min_length 1024;
    gzip_proxied any;
    gzip_types text/plain text/css text/xml text/javascript application/javascript application/json application/xml+rss;
    gzip_disable "msie6";
}
EOF
    
    # Update root path in config to match actual work dir if not /workspace
    if [ "$WORK_DIR" != "/workspace" ]; then
        sed -i "s|root /workspace/dist|root ${WORK_DIR}/dist|g" "$NGINX_CONF"
    fi
    
    # Enable site
    if [ -L "$NGINX_LINK" ]; then
        rm -f "$NGINX_LINK"
    fi
    ln -s "$NGINX_CONF" "$NGINX_LINK"
    
    # Remove default site if exists
    if [ -L "/etc/nginx/sites-enabled/default" ]; then
        rm -f "/etc/nginx/sites-enabled/default"
    fi
    
    # Test Nginx configuration
    if nginx -t; then
        success "Nginx configuration test passed."
        
        # Reload Nginx
        systemctl reload nginx
        success "Nginx reloaded successfully."
        
        info "UI will be available at: http://$(hostname -I | awk '{print $1}')"
    else
        error "Nginx configuration test failed."
        exit 1
    fi
}

# Display summary
show_summary() {
    echo ""
    echo "=========================================="
    success "DEPLOYMENT COMPLETED SUCCESSFULLY!"
    echo "=========================================="
    echo ""
    info "Log file: $LOG_FILE"
    info "Build directory: $WORK_DIR/dist"
    
    if [ "$SKIP_NGINX" = false ] && command -v nginx &> /dev/null && [ "$EUID" -eq 0 ]; then
        IP_ADDR=$(hostname -I | awk '{print $1}')
        echo ""
        info "Access your UI at: http://${IP_ADDR}"
        echo ""
        info "To restart Nginx: sudo systemctl restart nginx"
        info "To view Nginx logs: sudo tail -f /var/log/nginx/access.log"
    else
        echo ""
        if [ ! -d "dist" ]; then
             warn "Build directory 'dist' not found. Check logs for errors."
        else
             info "Manual deployment required or use a simple server:"
             info "Option A (Nginx): Copy contents of $WORK_DIR/dist to your web server root"
             info "Option B (Quick Test): cd $WORK_DIR/dist && npx serve"
        fi
    fi
    
    echo ""
    echo "=========================================="
}

# Main execution
main() {
    echo ""
    echo "=========================================="
    info "Starting Local UI Deployment"
    echo "=========================================="
    echo "Working Directory: $WORK_DIR"
    echo "Branch: $BRANCH"
    echo "Clean Build: $CLEAN_BUILD"
    echo "Skip Nginx: $SKIP_NGINX"
    echo "Log File: $LOG_FILE"
    echo "=========================================="
    echo ""
    
    check_permissions
    check_requirements
    setup_nodejs
    update_repo
    clean_build
    install_dependencies
    build_ui
    setup_nginx
    show_summary
}

# Run main function
main "$@"
