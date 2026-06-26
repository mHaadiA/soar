#!/bin/bash

###########################################
# CyberSOC Platform - Automated Deployment
# Multi-Platform Support: Ubuntu, Debian, CentOS, Rocky Linux, Docker
###########################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
CYBERSOC_VERSION="1.0.0"
INSTALL_DIR="/opt/cybersoc"
LOG_FILE="/var/log/cybersoc-install.log"

# Function to print colored output
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$LOG_FILE"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

# Function to detect OS
detect_os() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$ID
        OS_VERSION=$VERSION_ID
    elif type lsb_release >/dev/null 2>&1; then
        OS=$(lsb_release -si | tr '[:upper:]' '[:lower:]')
        OS_VERSION=$(lsb_release -sr)
    else
        OS=$(uname -s | tr '[:upper:]' '[:lower:]')
        OS_VERSION=$(uname -r)
    fi

    print_info "Detected OS: $OS $OS_VERSION"
}

# Function to check system requirements
check_requirements() {
    print_info "Checking system requirements..."

    # Check RAM
    TOTAL_RAM=$(free -g | awk '/^Mem:/{print $2}')
    if [ "$TOTAL_RAM" -lt 16 ]; then
        print_warning "Minimum 16GB RAM recommended. Current: ${TOTAL_RAM}GB"
    else
        print_success "RAM check passed: ${TOTAL_RAM}GB"
    fi

    # Check disk space
    DISK_SPACE=$(df -BG / | awk 'NR==2 {print $4}' | sed 's/G//')
    if [ "$DISK_SPACE" -lt 100 ]; then
        print_warning "Minimum 500GB disk space recommended. Current: ${DISK_SPACE}GB available"
    else
        print_success "Disk space check passed: ${DISK_SPACE}GB available"
    fi

    # Check CPU cores
    CPU_CORES=$(nproc)
    if [ "$CPU_CORES" -lt 4 ]; then
        print_warning "Minimum 4 CPU cores recommended. Current: ${CPU_CORES} cores"
    else
        print_success "CPU check passed: ${CPU_CORES} cores"
    fi
}

# Function to install Docker
install_docker() {
    print_info "Installing Docker..."

    if command -v docker &> /dev/null; then
        print_success "Docker already installed"
        docker --version
        return 0
    fi

    case $OS in
        ubuntu|debian)
            apt-get update
            apt-get install -y ca-certificates curl gnupg lsb-release
            mkdir -p /etc/apt/keyrings
            curl -fsSL https://download.docker.com/linux/$OS/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
            echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/$OS $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
            apt-get update
            apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
            ;;
        centos|rocky|rhel|almalinux)
            yum install -y yum-utils
            yum-config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo
            yum install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
            ;;
        *)
            print_error "Unsupported OS for automatic Docker installation: $OS"
            print_info "Please install Docker manually from https://docs.docker.com/engine/install/"
            exit 1
            ;;
    esac

    systemctl start docker
    systemctl enable docker
    print_success "Docker installed and started"
}

# Function to install Node.js
install_nodejs() {
    print_info "Checking Node.js..."

    if command -v node &> /dev/null; then
        NODE_VERSION=$(node --version)
        print_success "Node.js already installed: $NODE_VERSION"
        return 0
    fi

    curl -fsSL https://deb.nodesource.com/setup_20.x | bash -

    case $OS in
        ubuntu|debian)
            apt-get install -y nodejs
            ;;
        centos|rocky|rhel|almalinux)
            yum install -y nodejs
            ;;
    esac

    print_success "Node.js installed: $(node --version)"
}

# Function to configure kernel settings required by Elasticsearch and Wazuh
configure_kernel_parameters() {
    print_info "Configuring kernel parameters for search services..."

    cat > /etc/sysctl.d/99-cybersoc.conf <<EOF
vm.max_map_count=262144
fs.file-max=2097152
EOF

    sysctl --system >/dev/null
    print_success "Kernel parameters configured"
}

# Function to generate the Wazuh certificate bundle expected by the compose file
generate_wazuh_certs() {
    print_info "Generating Wazuh certificates..."

    local cert_dir="$INSTALL_DIR/wazuh-certs"
    mkdir -p "$cert_dir"

    if [ -f "$cert_dir/root-ca.pem" ] && [ -f "$cert_dir/filebeat.pem" ] && [ -f "$cert_dir/wazuh.indexer.pem" ] && [ -f "$cert_dir/wazuh.dashboard.pem" ]; then
        print_success "Wazuh certificates already exist"
        return 0
    fi

    local tmpdir
    tmpdir="$(mktemp -d)"

    cleanup_tmpdir() {
        rm -rf "$tmpdir"
    }
    trap cleanup_tmpdir RETURN

    create_signed_cert() {
        local cert_name="$1"
        local common_name="$2"
        local alt_names="$3"
        local key_path="$cert_dir/${cert_name}-key.pem"
        local cert_path="$cert_dir/${cert_name}.pem"
        local cnf_path="$tmpdir/${cert_name}.cnf"
        local csr_path="$tmpdir/${cert_name}.csr"

        openssl genrsa -out "$key_path" 4096 >/dev/null 2>&1

        cat > "$cnf_path" <<EOF
[ req ]
default_bits = 4096
prompt = no
default_md = sha256
distinguished_name = req_distinguished_name
req_extensions = req_ext

[ req_distinguished_name ]
C = US
ST = California
L = California
O = Wazuh
OU = Wazuh
CN = $common_name

[ req_ext ]
subjectAltName = @alt_names

[ alt_names ]
$alt_names
EOF

        openssl req -new -key "$key_path" -out "$csr_path" -config "$cnf_path" >/dev/null 2>&1
        openssl x509 -req -in "$csr_path" \
            -CA "$cert_dir/root-ca.pem" \
            -CAkey "$cert_dir/root-ca.key" \
            -CAcreateserial \
            -out "$cert_path" \
            -days 3650 \
            -sha256 \
            -extensions req_ext \
            -extfile "$cnf_path" >/dev/null 2>&1

        chmod 600 "$key_path"
        chmod 644 "$cert_path"
    }

    openssl genrsa -out "$cert_dir/root-ca.key" 4096 >/dev/null 2>&1
    openssl req -x509 -new -nodes \
        -key "$cert_dir/root-ca.key" \
        -sha256 \
        -days 3650 \
        -subj "/C=US/ST=California/L=California/O=Wazuh/OU=Wazuh/CN=Wazuh-Root-CA" \
        -out "$cert_dir/root-ca.pem" >/dev/null 2>&1
    chmod 600 "$cert_dir/root-ca.key"
    chmod 644 "$cert_dir/root-ca.pem"

    create_signed_cert "wazuh.indexer" "wazuh.indexer" "DNS.1 = wazuh.indexer\nDNS.2 = wazuh-indexer\nDNS.3 = localhost\nIP.1 = 127.0.0.1"
    create_signed_cert "admin" "admin" "DNS.1 = admin\nDNS.2 = localhost\nIP.1 = 127.0.0.1"
    create_signed_cert "wazuh.manager" "wazuh.manager" "DNS.1 = wazuh.manager\nDNS.2 = wazuh-manager\nDNS.3 = localhost\nIP.1 = 127.0.0.1"
    create_signed_cert "wazuh.dashboard" "wazuh.dashboard" "DNS.1 = wazuh.dashboard\nDNS.2 = wazuh-dashboard\nDNS.3 = localhost\nIP.1 = 127.0.0.1"

    cp "$cert_dir/root-ca.pem" "$cert_dir/root-ca-manager.pem"
    cp "$cert_dir/wazuh.manager.pem" "$cert_dir/filebeat.pem"
    cp "$cert_dir/wazuh.manager-key.pem" "$cert_dir/filebeat.key"
    chmod 644 "$cert_dir/root-ca-manager.pem" "$cert_dir/filebeat.pem"
    chmod 600 "$cert_dir/filebeat.key"

    print_success "Wazuh certificates generated in $cert_dir"
}

# Function to configure firewall
configure_firewall() {
    print_info "Configuring firewall..."

    if command -v ufw &> /dev/null; then
        ufw allow 22/tcp
        ufw allow 80/tcp
        ufw allow 443/tcp
        if [ -n "${SYSLOG_ALLOWED_FROM:-}" ]; then
            ufw allow from "$SYSLOG_ALLOWED_FROM" to any port 5514 proto tcp
            ufw allow from "$SYSLOG_ALLOWED_FROM" to any port 5514 proto udp
            print_success "UFW syslog ingress limited to $SYSLOG_ALLOWED_FROM"
        else
            print_warning "Syslog port 5514 is not opened by firewall. Set SYSLOG_ALLOWED_FROM=<EDR_IP_OR_CIDR> before install if Sangfor sends directly to this VM."
        fi
        ufw --force enable
        print_success "UFW firewall configured"
    elif command -v firewall-cmd &> /dev/null; then
        firewall-cmd --permanent --add-port=22/tcp
        firewall-cmd --permanent --add-port=80/tcp
        firewall-cmd --permanent --add-port=443/tcp
        if [ -n "${SYSLOG_ALLOWED_FROM:-}" ]; then
            firewall-cmd --permanent --add-rich-rule="rule family=\"ipv4\" source address=\"$SYSLOG_ALLOWED_FROM\" port protocol=\"tcp\" port=\"5514\" accept"
            firewall-cmd --permanent --add-rich-rule="rule family=\"ipv4\" source address=\"$SYSLOG_ALLOWED_FROM\" port protocol=\"udp\" port=\"5514\" accept"
            print_success "firewalld syslog ingress limited to $SYSLOG_ALLOWED_FROM"
        else
            print_warning "Syslog port 5514 is not opened by firewall. Set SYSLOG_ALLOWED_FROM=<EDR_IP_OR_CIDR> before install if Sangfor sends directly to this VM."
        fi
        firewall-cmd --reload
        print_success "firewalld configured"
    else
        print_warning "No firewall detected. Please configure manually."
    fi
}

# Function to create environment file
create_env_file() {
    print_info "Creating environment configuration..."

    if [ -f "$INSTALL_DIR/.env" ]; then
        print_warning "Environment file exists. Backing up..."
        cp "$INSTALL_DIR/.env" "$INSTALL_DIR/.env.backup.$(date +%Y%m%d%H%M%S)"
    fi

    get_existing_env_value() {
        local key="$1"
        local value=""

        if [ -f "$INSTALL_DIR/.env" ]; then
            value="$(grep -E "^${key}=" "$INSTALL_DIR/.env" | tail -n 1 | cut -d= -f2-)"
        fi

        printf '%s' "${!key:-$value}"
    }

    local jwt_secret
    local session_secret
    local postgres_db
    local postgres_user
    local postgres_password
    local database_url
    local initial_admin_password
    jwt_secret="$(get_existing_env_value JWT_SECRET)"
    session_secret="$(get_existing_env_value SESSION_SECRET)"
    postgres_db="$(get_existing_env_value POSTGRES_DB)"
    postgres_user="$(get_existing_env_value POSTGRES_USER)"
    postgres_password="$(get_existing_env_value POSTGRES_PASSWORD)"
    database_url="$(get_existing_env_value DATABASE_URL)"
    initial_admin_password="$(get_existing_env_value INITIAL_ADMIN_PASSWORD)"

    [ -n "$jwt_secret" ] || jwt_secret="$(openssl rand -base64 48)"
    [ -n "$session_secret" ] || session_secret="$(openssl rand -base64 48)"
    postgres_db="${POSTGRES_DB:-${postgres_db:-cybersoc_db}}"
    postgres_user="${POSTGRES_USER:-${postgres_user:-cybersoc}}"
    postgres_password="${POSTGRES_PASSWORD:-${postgres_password:-$(openssl rand -base64 24 | tr -d '/+=')}}"
    initial_admin_password="${INITIAL_ADMIN_PASSWORD:-${initial_admin_password:-$(openssl rand -base64 18 | tr -d '/+=')}}"
    database_url="postgresql://${postgres_user}:${postgres_password}@postgres:5432/${postgres_db}"

    # Bundled third-party tool secrets. Grafana/MISP/TheHive accept env-provided
    # secrets at first init, so we generate strong random values for them.
    local grafana_admin_password misp_admin_password misp_db_password misp_db_root_password thehive_secret
    local wazuh_api_password wazuh_indexer_password wazuh_dashboard_password
    grafana_admin_password="$(get_existing_env_value GRAFANA_ADMIN_PASSWORD)"
    misp_admin_password="$(get_existing_env_value MISP_ADMIN_PASSWORD)"
    misp_db_password="$(get_existing_env_value MISP_DB_PASSWORD)"
    misp_db_root_password="$(get_existing_env_value MISP_DB_ROOT_PASSWORD)"
    thehive_secret="$(get_existing_env_value THEHIVE_SECRET)"
    wazuh_api_password="$(get_existing_env_value WAZUH_API_PASSWORD)"
    wazuh_indexer_password="$(get_existing_env_value WAZUH_INDEXER_PASSWORD)"
    wazuh_dashboard_password="$(get_existing_env_value WAZUH_DASHBOARD_PASSWORD)"

    [ -n "$grafana_admin_password" ] || grafana_admin_password="$(openssl rand -base64 24 | tr -d '/+=')"
    # MISP enforces password complexity, so append guaranteed upper/lower/digit/special.
    [ -n "$misp_admin_password" ] || misp_admin_password="$(openssl rand -base64 18 | tr -d '/+=')Aa1!"
    [ -n "$misp_db_password" ] || misp_db_password="$(openssl rand -base64 24 | tr -d '/+=')"
    [ -n "$misp_db_root_password" ] || misp_db_root_password="$(openssl rand -base64 24 | tr -d '/+=')"
    [ -n "$thehive_secret" ] || thehive_secret="$(openssl rand -base64 48 | tr -d '/+=')"

    # Wazuh indexer/API/dashboard passwords are baked into the Wazuh security config,
    # so they cannot be randomised here without re-running Wazuh's securityadmin tool.
    # Default to the bundled-image values and flag them for rotation (SECRETS_MANAGEMENT.md).
    [ -n "$wazuh_api_password" ] || wazuh_api_password="wazuh"
    [ -n "$wazuh_indexer_password" ] || wazuh_indexer_password="admin"
    [ -n "$wazuh_dashboard_password" ] || wazuh_dashboard_password="kibanaserver"

    if [ -n "$(get_existing_env_value DATABASE_URL)" ]; then
        database_url="$(get_existing_env_value DATABASE_URL)"
    fi

    cat > "$INSTALL_DIR/.env" <<EOF
# CyberSOC Platform Configuration
# Generated: $(date)

# Frontend/API
VITE_API_URL=/api
FRONTEND_URL=http://$(hostname -I | awk '{print $1}')

# Local production database container
POSTGRES_DB=${postgres_db}
POSTGRES_USER=${postgres_user}
POSTGRES_PASSWORD=${postgres_password}
DATABASE_URL=${DATABASE_URL:-$database_url}

# Supabase Configuration
VITE_SUPABASE_URL=${VITE_SUPABASE_URL:-}
VITE_SUPABASE_ANON_KEY=${VITE_SUPABASE_ANON_KEY:-}
SUPABASE_URL=${SUPABASE_URL:-}
SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY:-}
SUPABASE_SERVICE_KEY=${SUPABASE_SERVICE_KEY:-}

# API Configuration
NODE_ENV=production
PORT=3001

# Security
JWT_SECRET=$jwt_secret
SESSION_SECRET=$session_secret
INITIAL_ADMIN_PASSWORD=$initial_admin_password
# Auth cookie "Secure" flag (true for https production deployments)
COOKIE_SECURE=true

# Bundled tools — Grafana / MISP / TheHive (generated strong secrets)
GRAFANA_ADMIN_USER=admin
GRAFANA_ADMIN_PASSWORD=$grafana_admin_password
MISP_ADMIN_EMAIL=admin@cybersoc.local
MISP_ADMIN_PASSWORD=$misp_admin_password
MISP_DB_PASSWORD=$misp_db_password
MISP_DB_ROOT_PASSWORD=$misp_db_root_password
THEHIVE_SECRET=$thehive_secret

# Wazuh bundled-image credentials — ROTATE via Wazuh tooling (see SECRETS_MANAGEMENT.md)
WAZUH_API_USER=wazuh
WAZUH_API_PASSWORD=$wazuh_api_password
WAZUH_INDEXER_USER=admin
WAZUH_INDEXER_PASSWORD=$wazuh_indexer_password
WAZUH_DASHBOARD_USER=kibanaserver
WAZUH_DASHBOARD_PASSWORD=$wazuh_dashboard_password

# Redis
REDIS_URL=redis://redis:6379
SYSLOG_PORT=5514

# Elasticsearch
ELASTICSEARCH_URL=http://elasticsearch:9200
EOF

    chmod 600 "$INSTALL_DIR/.env"
    print_success "Environment file created at $INSTALL_DIR/.env"
    print_warning "IMPORTANT: The installer now defaults to the real Postgres-backed production stack."
    print_warning "Initial CyberSOC admin password is stored in $INSTALL_DIR/.env as INITIAL_ADMIN_PASSWORD. Rotate it after first login."
}

# Function to copy project files
copy_project_files() {
    print_info "Copying project files to $INSTALL_DIR..."

    # Get the directory where the script is located
    SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

    # Copy all project files
    mkdir -p "$INSTALL_DIR"
    cp -r "$SCRIPT_DIR"/* "$INSTALL_DIR/" 2>/dev/null || true

    print_success "Project files copied"
}

# Function to deploy with Docker Compose
deploy_docker_compose() {
    print_info "Deploying CyberSOC with Docker Compose..."

    cd "$INSTALL_DIR"

    if [ ! -f "docker-compose.production.yml" ]; then
        print_error "docker-compose.production.yml not found in $INSTALL_DIR"
        print_info "Please ensure all project files are in $INSTALL_DIR"
        exit 1
    fi

    # Pull latest images
    print_info "Pulling Docker images (this may take several minutes)..."
    docker compose -f docker-compose.production.yml pull

    # Build custom images
    print_info "Building custom images..."
    docker compose -f docker-compose.production.yml build

    # Start services
    print_info "Starting all services..."
    docker compose -f docker-compose.production.yml up -d

    print_success "Docker containers started"

    # Wait for services to be healthy
    print_info "Waiting for services to be healthy (this may take 1-2 minutes)..."
    sleep 30

    # Check service health
    docker compose -f docker-compose.production.yml ps
}

# Function to setup monitoring
setup_monitoring() {
    print_info "Setting up monitoring..."

    mkdir -p "$INSTALL_DIR/monitoring"

    cat > "$INSTALL_DIR/monitoring/prometheus.yml" <<'EOF'
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: 'cybersoc-backend'
    static_configs:
      - targets: ['backend:3001']

  - job_name: 'wazuh'
    static_configs:
      - targets: ['wazuh-manager:55000']

  - job_name: 'elasticsearch'
    static_configs:
      - targets: ['elasticsearch:9200']

  - job_name: 'redis'
    static_configs:
      - targets: ['redis:6379']
EOF

    print_success "Monitoring configured"
}

# Function to run health checks
health_check() {
    print_info "Running health checks..."

    RETRY_COUNT=0
    MAX_RETRIES=30

    # Check frontend
    while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
        if curl -f http://localhost/health >/dev/null 2>&1; then
            print_success "Frontend is healthy"
            break
        fi
        RETRY_COUNT=$((RETRY_COUNT + 1))
        sleep 2
    done

    # Check backend
    if curl -f http://localhost:3001/health >/dev/null 2>&1; then
        print_success "Backend API is healthy"
    else
        print_warning "Backend API health check failed - may still be starting up"
    fi

    # Show container status
    print_info "Container status:"
    docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | grep cybersoc
}

# Function to print post-installation instructions
print_post_install() {
    clear
    echo ""
    echo "================================"
    print_success "CyberSOC Platform Deployed!"
    echo "================================"
    echo ""
    print_info "Services are running at:"
    echo "  - Frontend:        http://$(hostname -I | awk '{print $1}')"
    echo "  - Backend API:     http://127.0.0.1:3001 from the server, proxied publicly under /api"
    echo "  - Wazuh Dashboard: http://127.0.0.1:5601 from the server only"
    echo "  - MISP:            https://127.0.0.1:8443 from the server only"
    echo "  - TheHive:         http://127.0.0.1:9000 from the server only"
    echo "  - Grafana:         http://127.0.0.1:3000 from the server only"
    echo ""
    print_info "Generated credentials (stored in $INSTALL_DIR/.env, chmod 600 — never commit):"
    echo "  - CyberSOC: admin@cybersoc.local   -> INITIAL_ADMIN_PASSWORD"
    echo "  - Grafana:  admin                  -> GRAFANA_ADMIN_PASSWORD"
    echo "  - MISP:     admin@cybersoc.local   -> MISP_ADMIN_PASSWORD"
    echo "  - Wazuh:    bundled-image defaults -> WAZUH_* (ROTATE — see SECRETS_MANAGEMENT.md)"
    echo "  Read a value with: grep '^<VAR>=' $INSTALL_DIR/.env   |  Rotate with: scripts/rotate-secrets.sh"
    echo ""
    print_warning "IMPORTANT NEXT STEPS:"
    echo "  1. Keep only ports 80/443 public while validating the production dashboard"
    echo "  2. Restart services: cd $INSTALL_DIR && docker compose -f docker-compose.production.yml restart"
    echo "  3. Change all default passwords immediately"
    echo "  4. Review generated secrets and database credentials in $INSTALL_DIR/.env"
    echo "  5. For Sangfor syslog, allow TCP/UDP 5514 only from the EDR sender IP/CIDR"
    echo ""
    print_info "Useful Commands:"
    echo "  - View logs:    cd $INSTALL_DIR && docker compose -f docker-compose.production.yml logs -f"
    echo "  - Stop all:     cd $INSTALL_DIR && docker compose -f docker-compose.production.yml down"
    echo "  - Restart all:  cd $INSTALL_DIR && docker compose -f docker-compose.production.yml restart"
    echo "  - Update:       cd $INSTALL_DIR && git pull && docker compose -f docker-compose.production.yml up -d --build"
    echo ""
    print_info "Documentation:"
    echo "  - Deployment Guide: $INSTALL_DIR/DEPLOYMENT_GUIDE.md"
    echo "  - Operational Manual: $INSTALL_DIR/OPERATIONAL_MANUAL.md"
    echo "  - Quick Start: $INSTALL_DIR/QUICK_START.md"
    echo ""
    print_info "Logs location:"
    echo "  - Installation: $LOG_FILE"
    echo ""
    print_success "Deployment complete!"
    echo ""
}

# Main installation flow
main() {
    echo "================================"
    echo "CyberSOC Platform Installer"
    echo "Version: $CYBERSOC_VERSION"
    echo "================================"
    echo ""

    # Check if running as root
    if [ "$EUID" -ne 0 ]; then
        print_error "Please run as root or with sudo"
        exit 1
    fi

    # Create log directory
    mkdir -p "$(dirname "$LOG_FILE")"

    # Start installation
    print_info "Starting installation at $(date)"
    detect_os
    check_requirements

    # Install dependencies
    install_docker
    install_nodejs
    configure_kernel_parameters
    generate_wazuh_certs

    # Copy project files
    copy_project_files

    # Configure system
    configure_firewall
    create_env_file
    setup_monitoring

    # Deploy application
    deploy_docker_compose

    # Health checks
    print_info "Waiting for all services to stabilize..."
    sleep 20
    health_check

    # Print instructions
    print_post_install
}

# Trap errors
trap 'print_error "Installation failed on line $LINENO. Check $LOG_FILE for details."' ERR

# Run main installation
main "$@"
