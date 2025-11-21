#!/bin/bash
#
# Automated Setup Script for SBIR Analytics on DigitalOcean
#
# This script automates the deployment of SBIR Analytics on a fresh Ubuntu 22.04 droplet.
#
# Usage:
#   1. Create a DigitalOcean droplet (Ubuntu 22.04, 2GB+ RAM)
#   2. SSH into the droplet: ssh root@YOUR_DROPLET_IP
#   3. Run this script: bash <(curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/sbir-analytics/main/scripts/deploy/setup_digitalocean.sh)
#   4. Follow the prompts
#
# Or clone the repo first and run locally:
#   git clone https://github.com/YOUR_USERNAME/sbir-analytics.git /opt/sbir-analytics
#   cd /opt/sbir-analytics
#   bash scripts/deploy/setup_digitalocean.sh
#

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    log_error "Please run as root (use 'sudo bash' or login as root)"
    exit 1
fi

# Banner
cat << "EOF"
╔═══════════════════════════════════════════════════════════╗
║                                                           ║
║         SBIR Analytics Deployment Setup                  ║
║         DigitalOcean Ubuntu 22.04                        ║
║                                                           ║
╚═══════════════════════════════════════════════════════════╝

This script will:
  1. Update system packages
  2. Install Docker and Docker Compose
  3. Set up the application directory
  4. Configure environment variables
  5. Build and start services
  6. Configure firewall
  7. Set up automated backups

EOF

read -p "Continue? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    log_warning "Installation cancelled"
    exit 0
fi

# Configuration
APP_DIR="${APP_DIR:-/opt/sbir-analytics}"
REPO_URL="${REPO_URL:-https://github.com/YOUR_USERNAME/sbir-analytics.git}"
BACKUP_DIR="/opt/backups/sbir-analytics"

log_info "Installation directory: $APP_DIR"

# Step 1: Update system
log_info "Updating system packages..."
apt-get update -qq
apt-get upgrade -y -qq
log_success "System updated"

# Step 2: Install required packages
log_info "Installing required packages..."
apt-get install -y -qq \
    apt-transport-https \
    ca-certificates \
    curl \
    gnupg \
    lsb-release \
    git \
    ufw \
    nano
log_success "Required packages installed"

# Step 3: Install Docker
if command -v docker &> /dev/null; then
    log_warning "Docker already installed, skipping..."
else
    log_info "Installing Docker..."
    curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
    sh /tmp/get-docker.sh
    rm /tmp/get-docker.sh
    log_success "Docker installed"
fi

# Step 4: Install Docker Compose
if docker compose version &> /dev/null; then
    log_warning "Docker Compose already installed, skipping..."
else
    log_info "Installing Docker Compose..."
    apt-get install -y -qq docker-compose-plugin
    log_success "Docker Compose installed"
fi

# Verify Docker installation
DOCKER_VERSION=$(docker --version)
COMPOSE_VERSION=$(docker compose version)
log_success "Docker version: $DOCKER_VERSION"
log_success "Docker Compose version: $COMPOSE_VERSION"

# Step 5: Create application directory
log_info "Setting up application directory..."
if [ -d "$APP_DIR" ]; then
    log_warning "Directory $APP_DIR already exists"
    read -p "Do you want to remove it and start fresh? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf "$APP_DIR"
        log_info "Removed existing directory"
    else
        log_warning "Using existing directory"
    fi
else
    mkdir -p "$APP_DIR"
fi

cd "$APP_DIR"

# Step 6: Clone or update repository
if [ -d ".git" ]; then
    log_info "Updating repository..."
    git pull
else
    log_info "Cloning repository from $REPO_URL..."
    git clone "$REPO_URL" .
fi
log_success "Repository ready"

# Step 7: Configure environment variables
log_info "Configuring environment variables..."

if [ -f ".env.prod" ]; then
    log_warning ".env.prod already exists"
    read -p "Do you want to reconfigure it? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Using existing .env.prod"
    else
        rm .env.prod
    fi
fi

if [ ! -f ".env.prod" ]; then
    cp .env.prod.example .env.prod

    # Generate a random password for Neo4j
    NEO4J_PASS=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)

    # Replace placeholder password
    sed -i "s/CHANGE_THIS_TO_A_STRONG_PASSWORD/$NEO4J_PASS/g" .env.prod

    log_success "Environment configured with secure password"
    log_warning "Neo4j password: $NEO4J_PASS"
    log_warning "IMPORTANT: Save this password! It's stored in .env.prod"

    # Prompt for optional configurations
    read -p "Do you want to configure AWS S3? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        read -p "AWS Access Key ID: " AWS_KEY
        read -p "AWS Secret Access Key: " AWS_SECRET
        read -p "S3 Bucket Name: " S3_BUCKET
        read -p "AWS Region (default: us-east-1): " AWS_REGION
        AWS_REGION=${AWS_REGION:-us-east-1}

        sed -i "s|AWS_ACCESS_KEY_ID=|AWS_ACCESS_KEY_ID=$AWS_KEY|g" .env.prod
        sed -i "s|AWS_SECRET_ACCESS_KEY=|AWS_SECRET_ACCESS_KEY=$AWS_SECRET|g" .env.prod
        sed -i "s|SBIR_ETL__S3_BUCKET=|SBIR_ETL__S3_BUCKET=$S3_BUCKET|g" .env.prod
        sed -i "s|AWS_DEFAULT_REGION=us-east-1|AWS_DEFAULT_REGION=$AWS_REGION|g" .env.prod

        log_success "AWS S3 configured"
    fi
fi

# Step 8: Build Docker images
log_info "Building Docker images (this may take 5-10 minutes)..."
docker compose -f docker-compose.prod.yml build
log_success "Docker images built"

# Step 9: Start services
log_info "Starting services..."
docker compose -f docker-compose.prod.yml up -d
log_success "Services started"

# Wait for services to be healthy
log_info "Waiting for services to be healthy..."
sleep 10

# Check service status
SERVICE_STATUS=$(docker compose -f docker-compose.prod.yml ps)
echo "$SERVICE_STATUS"

# Step 10: Configure firewall
log_info "Configuring firewall..."

if ! command -v ufw &> /dev/null; then
    log_warning "UFW not available, skipping firewall configuration"
else
    # Check if UFW is active
    if ufw status | grep -q "Status: active"; then
        log_warning "UFW is already active"
    else
        # Allow SSH first (critical!)
        ufw allow 22/tcp
        ufw allow ssh

        # Allow Dagster UI
        ufw allow 3000/tcp

        # Enable UFW
        ufw --force enable

        log_success "Firewall configured"
    fi

    # Show firewall status
    log_info "Firewall status:"
    ufw status numbered
fi

# Step 11: Set up automated backups
log_info "Setting up automated backups..."

mkdir -p "$BACKUP_DIR"

cat > "$APP_DIR/backup.sh" <<'BACKUP_EOF'
#!/bin/bash
set -euo pipefail

BACKUP_DIR="/opt/backups/sbir-analytics"
DATE=$(date +%Y%m%d_%H%M%S)
APP_DIR="/opt/sbir-analytics"

mkdir -p "$BACKUP_DIR"

echo "[$(date)] Starting backup..."

# Backup Neo4j data
docker compose -f "$APP_DIR/docker-compose.prod.yml" exec -T neo4j \
  neo4j-admin database dump neo4j --to-path=/tmp/backup 2>/dev/null || true

docker cp sbir-neo4j-prod:/tmp/backup/neo4j.dump "$BACKUP_DIR/neo4j_$DATE.dump" 2>/dev/null || true

# Backup application data
if [ -d "$APP_DIR/data" ]; then
  tar -czf "$BACKUP_DIR/data_$DATE.tar.gz" -C "$APP_DIR" data/ 2>/dev/null || true
fi

# Keep only last 7 days of backups
find "$BACKUP_DIR" -name "*.dump" -mtime +7 -delete 2>/dev/null || true
find "$BACKUP_DIR" -name "*.tar.gz" -mtime +7 -delete 2>/dev/null || true

echo "[$(date)] Backup completed: $DATE"
BACKUP_EOF

chmod +x "$APP_DIR/backup.sh"

# Add to crontab (daily at 2 AM)
CRON_JOB="0 2 * * * $APP_DIR/backup.sh >> /var/log/sbir-backup.log 2>&1"
(crontab -l 2>/dev/null | grep -v "$APP_DIR/backup.sh"; echo "$CRON_JOB") | crontab -

log_success "Automated backups configured (runs daily at 2 AM)"

# Step 12: Create management scripts
log_info "Creating management scripts..."

# Status script
cat > "$APP_DIR/status.sh" <<'STATUS_EOF'
#!/bin/bash
cd /opt/sbir-analytics
docker compose -f docker-compose.prod.yml ps
echo ""
echo "Resource usage:"
docker stats --no-stream
STATUS_EOF
chmod +x "$APP_DIR/status.sh"

# Logs script
cat > "$APP_DIR/logs.sh" <<'LOGS_EOF'
#!/bin/bash
cd /opt/sbir-analytics
docker compose -f docker-compose.prod.yml logs -f "$@"
LOGS_EOF
chmod +x "$APP_DIR/logs.sh"

# Restart script
cat > "$APP_DIR/restart.sh" <<'RESTART_EOF'
#!/bin/bash
cd /opt/sbir-analytics
docker compose -f docker-compose.prod.yml restart
RESTART_EOF
chmod +x "$APP_DIR/restart.sh"

# Update script
cat > "$APP_DIR/update.sh" <<'UPDATE_EOF'
#!/bin/bash
set -euo pipefail
cd /opt/sbir-analytics
echo "Pulling latest changes..."
git pull
echo "Stopping services..."
docker compose -f docker-compose.prod.yml down
echo "Rebuilding images..."
docker compose -f docker-compose.prod.yml build
echo "Starting services..."
docker compose -f docker-compose.prod.yml up -d
echo "Update complete!"
UPDATE_EOF
chmod +x "$APP_DIR/update.sh"

log_success "Management scripts created"

# Get server IP
SERVER_IP=$(hostname -I | awk '{print $1}')

# Final output
cat << EOF

╔═══════════════════════════════════════════════════════════╗
║                                                           ║
║         🎉  Installation Complete! 🎉                    ║
║                                                           ║
╚═══════════════════════════════════════════════════════════╝

Access your application:
  🌐 Dagster UI: http://$SERVER_IP:3000

Important information:
  📁 App directory: $APP_DIR
  🔐 Neo4j password: Check $APP_DIR/.env.prod
  📊 View status: $APP_DIR/status.sh
  📋 View logs: $APP_DIR/logs.sh
  🔄 Restart: $APP_DIR/restart.sh
  ⬆️  Update: $APP_DIR/update.sh
  💾 Backups: $BACKUP_DIR (daily at 2 AM)

Useful commands:
  # Check service status
  cd $APP_DIR && docker compose -f docker-compose.prod.yml ps

  # View logs
  cd $APP_DIR && docker compose -f docker-compose.prod.yml logs -f

  # Restart services
  cd $APP_DIR && docker compose -f docker-compose.prod.yml restart

  # Stop services
  cd $APP_DIR && docker compose -f docker-compose.prod.yml down

  # Start services
  cd $APP_DIR && docker compose -f docker-compose.prod.yml up -d

Next steps:
  1. Visit http://$SERVER_IP:3000 to access Dagster UI
  2. Configure your domain name (optional)
  3. Set up SSL with Let's Encrypt (optional)
  4. Run your first pipeline!

For detailed documentation, see:
  $APP_DIR/docs/deployment/CLOUD_DEPLOYMENT.md

EOF

log_success "Setup complete! Enjoy your SBIR Analytics deployment! 🚀"
