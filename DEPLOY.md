# Quick Cloud Deployment Guide

Deploy SBIR Analytics to a cheap cloud environment in under 15 minutes!

## 🚀 One-Line Deploy (DigitalOcean)

The fastest way to deploy:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/YOUR_USERNAME/sbir-analytics/main/scripts/deploy/setup_digitalocean.sh)
```

This script will:
- ✅ Install Docker and dependencies
- ✅ Clone the repository
- ✅ Configure environment variables
- ✅ Build and start services
- ✅ Set up automated backups
- ✅ Configure firewall

## 💰 Cost Comparison

| Platform | Cost/Month | Setup Time | Difficulty |
|----------|-----------|------------|------------|
| **DigitalOcean** ⭐ | $6-12 | 15 min | Easy |
| Railway | $5-15 | 10 min | Very Easy |
| Fly.io | $3-10 | 15 min | Medium |
| AWS Lightsail | $10+ | 20 min | Medium |

## 📋 Quick Start (DigitalOcean)

### 1. Create a Droplet

1. Sign up at [DigitalOcean](https://www.digitalocean.com/) (get $200 free credit!)
2. Create a new Droplet:
   - **Image**: Ubuntu 22.04 LTS
   - **Size**: Basic - 2GB RAM ($12/month) recommended
   - **Datacenter**: Choose closest to you
3. SSH into your droplet:
   ```bash
   ssh root@YOUR_DROPLET_IP
   ```

### 2. Run the Setup Script

```bash
# Clone the repository
git clone https://github.com/YOUR_USERNAME/sbir-analytics.git /opt/sbir-analytics
cd /opt/sbir-analytics

# Run the setup script
bash scripts/deploy/setup_digitalocean.sh
```

### 3. Access Your Application

Visit `http://YOUR_DROPLET_IP:3000` in your browser!

## 🛠️ Manual Setup

If you prefer manual control, see [detailed documentation](docs/deployment/CLOUD_DEPLOYMENT.md).

### Quick Manual Steps

```bash
# 1. Install Docker
curl -fsSL https://get.docker.com | sh
apt-get install -y docker-compose-plugin

# 2. Clone repository
git clone https://github.com/YOUR_USERNAME/sbir-analytics.git /opt/sbir-analytics
cd /opt/sbir-analytics

# 3. Configure environment
cp .env.prod.example .env.prod
nano .env.prod  # Set NEO4J_PASSWORD and other settings

# 4. Start services
docker compose -f docker-compose.prod.yml build
docker compose -f docker-compose.prod.yml up -d

# 5. Check status
docker compose -f docker-compose.prod.yml ps
```

## 🔧 Common Commands

```bash
# View status
cd /opt/sbir-analytics && docker compose -f docker-compose.prod.yml ps

# View logs
cd /opt/sbir-analytics && docker compose -f docker-compose.prod.yml logs -f

# Restart services
cd /opt/sbir-analytics && docker compose -f docker-compose.prod.yml restart

# Update application
cd /opt/sbir-analytics && bash update.sh

# Manual backup
cd /opt/sbir-analytics && bash backup.sh
```

## 🔒 Security Checklist

After deployment:

- [ ] Change Neo4j default password
- [ ] Configure firewall (ports 22, 3000 only)
- [ ] Set up SSH key authentication
- [ ] Disable password SSH login
- [ ] Configure automated backups
- [ ] Set up SSL/HTTPS (optional)
- [ ] Configure domain name (optional)

## 📊 Resource Requirements

### Minimum (Budget - $6/month)
- 1GB RAM
- 1 vCPU
- 25GB SSD
- ⚠️ May be slow for large datasets

### Recommended ($12/month) ⭐
- 2GB RAM
- 1 vCPU
- 50GB SSD
- ✅ Good performance for most workloads

### Optimal ($24/month)
- 4GB RAM
- 2 vCPU
- 80GB SSD
- ✅ Best performance, handles large datasets

## 🐛 Troubleshooting

### Services won't start
```bash
# Check logs
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml logs

# Check if ports are in use
netstat -tlnp | grep -E '3000|7474|7687'
```

### Out of memory
```bash
# Add swap space
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab
```

### Can't connect to Neo4j
```bash
# Test Neo4j connection
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml exec neo4j \
  cypher-shell -u neo4j -p YOUR_PASSWORD "RETURN 1;"
```

## 📚 Documentation

- [Detailed Deployment Guide](docs/deployment/CLOUD_DEPLOYMENT.md)
- [Architecture Overview](docs/architecture/)
- [Configuration Guide](docs/configuration/)

## 🆘 Support

- Open an issue on GitHub
- Check existing issues and discussions
- Review troubleshooting section in [CLOUD_DEPLOYMENT.md](docs/deployment/CLOUD_DEPLOYMENT.md)

## 🎯 Next Steps

After successful deployment:

1. ✅ Access Dagster UI at `http://YOUR_IP:3000`
2. ✅ Configure your data sources
3. ✅ Run your first pipeline
4. ✅ Set up domain name and SSL (optional)
5. ✅ Configure monitoring and alerts
6. ✅ Schedule regular jobs

---

**Estimated deployment time**: 10-15 minutes
**Monthly cost**: $6-12 (DigitalOcean)
**Difficulty**: Easy (automated script) to Medium (manual setup)

Happy deploying! 🚀
