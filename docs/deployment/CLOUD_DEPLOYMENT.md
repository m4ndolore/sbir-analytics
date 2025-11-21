# Cheap Cloud Deployment Guide for SBIR Analytics

This guide covers deploying the SBIR Analytics pipeline to cost-effective cloud platforms. We'll focus on three options that offer the best value for money:

1. **DigitalOcean Droplet** - Most cost-effective ($6-12/month) ⭐ Recommended
2. **Railway** - Easiest deployment ($5+ usage-based)
3. **Fly.io** - Good balance ($3-10/month)

## Cost Comparison

| Platform | Monthly Cost | RAM | CPU | Storage | Notes |
|----------|-------------|-----|-----|---------|-------|
| DigitalOcean | $6-12 | 1-2GB | 1 vCPU | 25-50GB | Best value, predictable |
| Railway | $5+ | Usage-based | Flexible | 100GB | Pay per use, can vary |
| Fly.io | $3-10 | 256MB-1GB | Shared | 3GB free | Free tier available |
| AWS Lightsail | $10 | 2GB | 1 vCPU | 60GB | Good but pricier |

---

## Option 1: DigitalOcean Droplet (Recommended) ⭐

**Cost: $6-12/month | Setup Time: 15 minutes**

### Why DigitalOcean?
- Most predictable pricing
- Full control over the environment
- Docker Compose works perfectly
- Great for multi-service applications
- Excellent documentation and support

### Prerequisites
- DigitalOcean account ([get $200 free credit](https://www.digitalocean.com/))
- Local machine with SSH
- Domain name (optional, but recommended)

### Step 1: Create a Droplet

1. Log into DigitalOcean
2. Click "Create" → "Droplets"
3. Choose configuration:
   - **Image**: Ubuntu 22.04 LTS
   - **Plan**: Basic
   - **CPU**: Regular (1 vCPU, 2GB RAM) - $12/month
     - Or: 1GB RAM for $6/month (minimal, may be slow)
   - **Datacenter**: Choose closest to you
   - **Authentication**: SSH Key (recommended) or Password
   - **Hostname**: sbir-analytics

4. Click "Create Droplet"
5. Note your droplet's IP address

### Step 2: Initial Server Setup

SSH into your droplet:

```bash
ssh root@YOUR_DROPLET_IP
```

Update system and install Docker:

```bash
# Update package list
apt-get update
apt-get upgrade -y

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sh get-docker.sh

# Install Docker Compose
apt-get install -y docker-compose-plugin

# Verify installation
docker --version
docker compose version

# Create app directory
mkdir -p /opt/sbir-analytics
cd /opt/sbir-analytics
```

### Step 3: Deploy the Application

Clone your repository:

```bash
# Install git if needed
apt-get install -y git

# Clone your repo (use your actual repo URL)
git clone https://github.com/YOUR_USERNAME/sbir-analytics.git .

# Or upload files via SCP from your local machine:
# scp -r /path/to/sbir-analytics root@YOUR_DROPLET_IP:/opt/sbir-analytics
```

Set up environment variables:

```bash
# Copy example env file
cp .env.prod.example .env.prod

# Edit with your values
nano .env.prod

# IMPORTANT: Set a strong Neo4j password!
# NEO4J_PASSWORD=your_secure_password_here
```

Build and start services:

```bash
# Build Docker images (this may take 5-10 minutes)
docker compose -f docker-compose.prod.yml build

# Start services
docker compose -f docker-compose.prod.yml up -d

# Check status
docker compose -f docker-compose.prod.yml ps

# View logs
docker compose -f docker-compose.prod.yml logs -f
```

### Step 4: Configure Firewall

```bash
# Install UFW firewall
apt-get install -y ufw

# Allow SSH (IMPORTANT: Do this first!)
ufw allow ssh
ufw allow 22/tcp

# Allow Dagster UI
ufw allow 3000/tcp

# Allow Neo4j (only if you need external access)
# ufw allow 7474/tcp
# ufw allow 7687/tcp

# Enable firewall
ufw --force enable

# Check status
ufw status
```

### Step 5: Access Your Application

Visit `http://YOUR_DROPLET_IP:3000` to access the Dagster UI!

### Step 6: Set Up Domain (Optional)

1. Point your domain's A record to your droplet IP
2. Install Nginx as reverse proxy:

```bash
apt-get install -y nginx

# Create Nginx config
cat > /etc/nginx/sites-available/sbir-analytics <<'EOF'
server {
    listen 80;
    server_name your-domain.com;

    location / {
        proxy_pass http://localhost:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
EOF

# Enable site
ln -s /etc/nginx/sites-available/sbir-analytics /etc/nginx/sites-enabled/
nginx -t
systemctl restart nginx

# Allow HTTP traffic
ufw allow 'Nginx Full'
```

3. Install SSL certificate (free with Let's Encrypt):

```bash
apt-get install -y certbot python3-certbot-nginx
certbot --nginx -d your-domain.com
```

### Step 7: Set Up Automatic Backups

Create backup script:

```bash
cat > /opt/sbir-analytics/backup.sh <<'EOF'
#!/bin/bash
BACKUP_DIR="/opt/backups/sbir-analytics"
DATE=$(date +%Y%m%d_%H%M%S)

mkdir -p "$BACKUP_DIR"

# Backup Neo4j data
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml exec -T neo4j \
  neo4j-admin database dump neo4j --to-path=/tmp/backup

docker cp sbir-neo4j-prod:/tmp/backup/neo4j.dump "$BACKUP_DIR/neo4j_$DATE.dump"

# Backup application data
tar -czf "$BACKUP_DIR/data_$DATE.tar.gz" -C /opt/sbir-analytics data/

# Keep only last 7 days of backups
find "$BACKUP_DIR" -name "*.dump" -mtime +7 -delete
find "$BACKUP_DIR" -name "*.tar.gz" -mtime +7 -delete

echo "Backup completed: $DATE"
EOF

chmod +x /opt/sbir-analytics/backup.sh

# Schedule daily backups at 2 AM
(crontab -l 2>/dev/null; echo "0 2 * * * /opt/sbir-analytics/backup.sh >> /var/log/sbir-backup.log 2>&1") | crontab -
```

### Step 8: Monitoring and Maintenance

Check service health:

```bash
# View all services
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml ps

# Check logs
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml logs -f dagster-webserver

# Check resource usage
docker stats

# Check disk space
df -h
```

Update your application:

```bash
cd /opt/sbir-analytics

# Pull latest changes
git pull

# Rebuild and restart
docker compose -f docker-compose.prod.yml down
docker compose -f docker-compose.prod.yml build
docker compose -f docker-compose.prod.yml up -d
```

---

## Option 2: Railway

**Cost: $5+ usage-based | Setup Time: 10 minutes**

### Prerequisites
- Railway account ([sign up](https://railway.app))
- GitHub account (for deployment)

### Step 1: Prepare Your Repository

1. Push your code to GitHub if not already there
2. Ensure `docker-compose.prod.yml` is in your repo
3. Create `railway.toml` in project root:

```toml
[build]
builder = "DOCKERFILE"
dockerfilePath = "Dockerfile"

[deploy]
startCommand = "docker compose -f docker-compose.prod.yml up"
restartPolicyType = "ALWAYS"
```

### Step 2: Deploy to Railway

1. Go to [Railway Dashboard](https://railway.app/dashboard)
2. Click "New Project" → "Deploy from GitHub repo"
3. Select your repository
4. Railway will automatically detect Docker and deploy

### Step 3: Configure Environment Variables

1. Go to your project → "Variables" tab
2. Add all variables from `.env.prod.example`
3. Click "Deploy" to restart with new variables

### Step 4: Access Your Application

Railway will provide a public URL. Your app will be available at:
`https://your-app-name.up.railway.app`

---

## Option 3: Fly.io

**Cost: $3-10/month | Setup Time: 15 minutes**

### Prerequisites
- Fly.io account ([sign up](https://fly.io))
- `flyctl` CLI installed

### Step 1: Install Fly CLI

```bash
# macOS
brew install flyctl

# Linux
curl -L https://fly.io/install.sh | sh

# Windows (PowerShell)
powershell -Command "iwr https://fly.io/install.ps1 -useb | iex"

# Login
flyctl auth login
```

### Step 2: Create fly.toml

Create `fly.toml` in project root:

```toml
app = "sbir-analytics"
primary_region = "iad"

[build]
  dockerfile = "Dockerfile"

[env]
  ENVIRONMENT = "production"
  PYTHONUNBUFFERED = "1"

[[services]]
  internal_port = 3000
  protocol = "tcp"

  [[services.ports]]
    handlers = ["http"]
    port = 80

  [[services.ports]]
    handlers = ["tls", "http"]
    port = 443

[mounts]
  source = "data"
  destination = "/app/data"
```

### Step 3: Deploy

```bash
# Create app
flyctl launch --no-deploy

# Create volume for persistent data
flyctl volumes create data --size 10

# Set secrets
flyctl secrets set NEO4J_PASSWORD=your_secure_password

# Deploy
flyctl deploy
```

### Step 4: Access Your Application

```bash
# Open in browser
flyctl open

# Check status
flyctl status

# View logs
flyctl logs
```

---

## Troubleshooting

### Service Won't Start

```bash
# Check logs
docker compose -f docker-compose.prod.yml logs

# Check if ports are in use
netstat -tlnp | grep -E '3000|7474|7687'

# Restart services
docker compose -f docker-compose.prod.yml restart
```

### Out of Memory

If you're running on 1GB RAM:

1. Reduce Neo4j memory in `docker-compose.prod.yml`:
   ```yaml
   - NEO4J_server_memory_heap_max__size=384M
   - NEO4J_server_memory_heap_initial__size=192M
   ```

2. Enable swap:
   ```bash
   fallocate -l 2G /swapfile
   chmod 600 /swapfile
   mkswap /swapfile
   swapon /swapfile
   echo '/swapfile none swap sw 0 0' >> /etc/fstab
   ```

### Neo4j Connection Issues

```bash
# Check if Neo4j is running
docker compose -f docker-compose.prod.yml ps neo4j

# Test connection
docker compose -f docker-compose.prod.yml exec neo4j \
  cypher-shell -u neo4j -p YOUR_PASSWORD "RETURN 1;"

# Check Neo4j logs
docker compose -f docker-compose.prod.yml logs neo4j
```

### Disk Space Full

```bash
# Clean up Docker
docker system prune -a --volumes

# Check space
df -h

# Clean old logs
find /var/log -name "*.log" -mtime +30 -delete
```

---

## Performance Optimization

### For Small Instances (1-2GB RAM)

1. **Reduce parallel processing**:
   Edit `.env.prod`:
   ```bash
   SBIR_ETL__DUCKDB__THREADS=1
   SBIR_ETL__DUCKDB__MEMORY_LIMIT=256MB
   ```

2. **Run jobs during off-peak hours**:
   Schedule intensive jobs for 2-4 AM

3. **Enable compression**:
   Compress data files to save disk space

4. **Use S3 for large datasets**:
   Instead of storing locally, use AWS S3

---

## Security Best Practices

1. **Strong passwords**: Use 20+ character passwords
2. **Firewall**: Only open necessary ports
3. **SSH keys**: Disable password authentication
4. **Updates**: Keep system and Docker updated
5. **Backups**: Automate daily backups
6. **HTTPS**: Always use SSL/TLS for web access
7. **Monitoring**: Set up alerts for downtime

---

## Cost Optimization Tips

1. **Use DigitalOcean's $200 credit** for first 60 days
2. **Schedule intensive jobs** during your sleeping hours
3. **Use S3 instead of local storage** for large datasets
4. **Compress data** before storage
5. **Monitor usage** to catch issues early
6. **Clean up unused Docker images** regularly
7. **Use Cloudflare** for free CDN and DDoS protection

---

## Next Steps

After deployment:

1. ✅ Access Dagster UI
2. ✅ Run your first pipeline
3. ✅ Set up monitoring
4. ✅ Configure automated backups
5. ✅ Set up SSL certificate
6. ✅ Configure alerts

---

## Support

- **DigitalOcean Docs**: https://docs.digitalocean.com
- **Railway Docs**: https://docs.railway.app
- **Fly.io Docs**: https://fly.io/docs
- **Docker Compose**: https://docs.docker.com/compose

---

## Estimated Monthly Costs

| Component | DigitalOcean | Railway | Fly.io |
|-----------|-------------|---------|--------|
| Compute | $6-12 | $5-15 | $3-10 |
| Storage (10GB) | Included | Included | Included |
| Bandwidth (1TB) | Included | Included | Included |
| Backups | Free (DIY) | $2-5 | $2-5 |
| **Total** | **$6-12** | **$7-20** | **$5-15** |

**Recommended**: Start with DigitalOcean $12/month droplet for reliable performance.
