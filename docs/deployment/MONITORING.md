# Monitoring and Observability Guide

Comprehensive monitoring setup for SBIR Analytics on cheap cloud infrastructure.

## 📊 Monitoring Stack (Free Tier)

We'll use lightweight, free tools that work great on budget cloud instances:

1. **Health Check Script** - Custom monitoring (included)
2. **UptimeRobot** - External uptime monitoring (free tier: 50 monitors)
3. **Grafana Cloud** - Metrics and dashboards (free tier: 10k series)
4. **Better Stack** - Log aggregation (free tier: 1GB/month)
5. **Slack/Email** - Alerts and notifications (free)

## 🚀 Quick Start

### 1. Set Up Health Check Monitoring

The included health check script monitors all services and system resources.

```bash
# Copy the health check script
cd /opt/sbir-analytics

# Test it
bash scripts/monitoring/healthcheck.sh

# Schedule it to run every 5 minutes
(crontab -l 2>/dev/null; echo "*/5 * * * * /opt/sbir-analytics/scripts/monitoring/healthcheck.sh >> /var/log/sbir-healthcheck.log 2>&1") | crontab -
```

### 2. Configure Slack Alerts (Optional)

1. Create a Slack webhook:
   - Go to https://api.slack.com/apps
   - Create new app → Incoming Webhooks
   - Copy webhook URL

2. Add to health check:
   ```bash
   export SLACK_WEBHOOK="https://hooks.slack.com/services/YOUR/WEBHOOK/URL"

   # Test alert
   scripts/monitoring/healthcheck.sh --slack-webhook "$SLACK_WEBHOOK"

   # Add to crontab
   (crontab -l 2>/dev/null | grep -v healthcheck.sh; \
    echo "*/5 * * * * SLACK_WEBHOOK='$SLACK_WEBHOOK' /opt/sbir-analytics/scripts/monitoring/healthcheck.sh") | crontab -
   ```

## 🔍 What Gets Monitored

### Service Health
- ✅ Neo4j database status
- ✅ Dagster webserver status
- ✅ Dagster daemon status
- ✅ Dagster UI accessibility

### System Resources
- 💾 Disk space usage (alerts at 80%, 90%)
- 🧠 Memory usage (alerts at 85%, 95%)
- 🖥️ CPU usage
- 📊 Docker container stats

### Application Metrics
- 📈 Pipeline run success/failure
- ⏱️ Pipeline execution time
- 📁 Data processing volume
- 🔄 Neo4j query performance

## 📈 External Uptime Monitoring (Free)

### UptimeRobot Setup

1. Sign up at [UptimeRobot](https://uptimerobot.com) (free tier)

2. Add monitors:
   - **Monitor 1**: Dagster UI
     - Type: HTTP(s)
     - URL: `http://YOUR_IP:3000/server_info`
     - Interval: 5 minutes

   - **Monitor 2**: Neo4j HTTP
     - Type: HTTP(s)
     - URL: `http://YOUR_IP:7474`
     - Interval: 5 minutes

3. Configure alerts:
   - Email notifications
   - Slack integration
   - SMS (paid feature)

### Healthchecks.io Alternative

Free tier with 20 checks:

```bash
# Create healthcheck at https://healthchecks.io

# Add to your cron jobs
HEALTHCHECK_URL="https://hc-ping.com/YOUR-UUID"

# Modify crontab
*/5 * * * * /opt/sbir-analytics/scripts/monitoring/healthcheck.sh && curl -fsS -m 10 "$HEALTHCHECK_URL" > /dev/null
```

## 📊 Docker Monitoring

### Built-in Docker Stats

Create a stats monitoring script:

```bash
cat > /opt/sbir-analytics/scripts/monitoring/docker-stats.sh <<'EOF'
#!/bin/bash
# Save Docker stats to log file
docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}" > /var/log/docker-stats.log
EOF

chmod +x /opt/sbir-analytics/scripts/monitoring/docker-stats.sh

# Run every 15 minutes
(crontab -l; echo "*/15 * * * * /opt/sbir-analytics/scripts/monitoring/docker-stats.sh") | crontab -
```

### View Current Stats

```bash
# Real-time stats
docker stats

# One-time snapshot
docker stats --no-stream

# Specific service
docker stats sbir-neo4j-prod
```

## 📝 Log Management

### 1. Centralized Logging with Docker

View logs for all services:

```bash
# All logs
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml logs

# Follow logs in real-time
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml logs -f

# Specific service
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml logs -f dagster-webserver

# Last 100 lines
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml logs --tail=100

# Search logs
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml logs | grep ERROR
```

### 2. Log Rotation

Configure log rotation to prevent disk space issues:

```bash
# Create Docker daemon config
cat > /etc/docker/daemon.json <<EOF
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}
EOF

# Restart Docker
systemctl restart docker

# Restart containers
cd /opt/sbir-analytics
docker compose -f docker-compose.prod.yml restart
```

### 3. Better Stack (Logtail) Integration (Optional)

Free tier: 1GB logs/month

1. Sign up at [Better Stack](https://betterstack.com)
2. Create a source and get token
3. Add to docker-compose.prod.yml:

```yaml
services:
  dagster-webserver:
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"
        labels: "service=dagster-webserver"
```

## 🎯 Dagster-Specific Monitoring

### Pipeline Run Monitoring

Dagster has built-in monitoring via the UI:

1. **Access Dagster UI**: `http://YOUR_IP:3000`

2. **Monitor Pipeline Runs**:
   - Go to "Runs" tab
   - View all pipeline executions
   - Check success/failure rates
   - View execution logs

3. **Set Up Run Failure Alerts**:
   Configure in your Dagster code using sensors:

```python
# Add to your Dagster repository
from dagster import run_failure_sensor, RunFailureSensorContext

@run_failure_sensor
def slack_on_run_failure(context: RunFailureSensorContext):
    # Send Slack notification on pipeline failure
    slack_webhook = os.getenv("SLACK_WEBHOOK")
    if slack_webhook:
        requests.post(
            slack_webhook,
            json={
                "text": f"🚨 Pipeline failed: {context.dagster_run.job_name}"
            }
        )
```

### Asset Monitoring

Monitor data asset freshness and quality:

1. Go to "Assets" tab in Dagster UI
2. Check last materialization times
3. View asset lineage
4. Check data quality checks

## 📧 Alert Configuration

### Email Alerts

Install and configure mail:

```bash
# Install mailutils
apt-get install -y mailutils

# Configure with your SMTP (e.g., Gmail)
# Follow prompts to configure
dpkg-reconfigure postfix

# Test email
echo "Test from SBIR Analytics" | mail -s "Test Email" your@email.com
```

### Slack Alerts

Already configured in health check script. Add to other scripts:

```bash
# Example Slack notification
SLACK_WEBHOOK="https://hooks.slack.com/services/YOUR/WEBHOOK"
MESSAGE="Your alert message"

curl -X POST -H 'Content-type: application/json' \
  --data "{\"text\":\"$MESSAGE\"}" \
  "$SLACK_WEBHOOK"
```

### Discord Webhook (Alternative)

```bash
DISCORD_WEBHOOK="https://discord.com/api/webhooks/YOUR/WEBHOOK"
MESSAGE="Your alert message"

curl -X POST -H 'Content-type: application/json' \
  --data "{\"content\":\"$MESSAGE\"}" \
  "$DISCORD_WEBHOOK"
```

## 🔔 Alert Rules

Recommended alert thresholds:

| Metric | Warning | Critical | Action |
|--------|---------|----------|--------|
| Disk Space | 80% | 90% | Clean up data, expand storage |
| Memory | 85% | 95% | Restart services, upgrade instance |
| CPU | 80% | 95% | Check for runaway processes |
| Service Down | N/A | Immediate | Restart service, check logs |
| Pipeline Failure | N/A | Immediate | Check error logs, debug |

## 📊 Grafana Cloud Setup (Optional)

Free tier: 10k metrics series, 50GB logs, 50GB traces

### 1. Sign Up and Get Credentials

1. Sign up at [Grafana Cloud](https://grafana.com/products/cloud/)
2. Get your Prometheus endpoint and API key

### 2. Install Prometheus Node Exporter

```bash
# Download and install
cd /tmp
wget https://github.com/prometheus/node_exporter/releases/download/v1.7.0/node_exporter-1.7.0.linux-amd64.tar.gz
tar xvfz node_exporter-1.7.0.linux-amd64.tar.gz
sudo cp node_exporter-1.7.0.linux-amd64/node_exporter /usr/local/bin/

# Create systemd service
sudo tee /etc/systemd/system/node_exporter.service > /dev/null <<EOF
[Unit]
Description=Node Exporter
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/node_exporter

[Install]
WantedBy=multi-user.target
EOF

# Start service
sudo systemctl daemon-reload
sudo systemctl start node_exporter
sudo systemctl enable node_exporter
```

### 3. Install Grafana Agent

```bash
# Add Grafana repository
mkdir -p /etc/apt/keyrings/
wget -q -O - https://apt.grafana.com/gpg.key | gpg --dearmor > /etc/apt/keyrings/grafana.gpg

echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" | tee /etc/apt/sources.list.d/grafana.list

# Install agent
apt-get update
apt-get install -y grafana-agent

# Configure agent with your Grafana Cloud credentials
# Edit /etc/grafana-agent.yaml with your settings

systemctl start grafana-agent
systemctl enable grafana-agent
```

## 🛡️ Security Monitoring

### 1. Monitor Failed SSH Attempts

```bash
# View recent failed attempts
grep "Failed password" /var/log/auth.log | tail -20

# Set up alert for too many failed attempts
cat > /opt/sbir-analytics/scripts/monitoring/ssh-monitor.sh <<'EOF'
#!/bin/bash
FAILED_COUNT=$(grep "Failed password" /var/log/auth.log | grep "$(date +%b\ %d)" | wc -l)
if [ "$FAILED_COUNT" -gt 10 ]; then
  # Send alert
  echo "Warning: $FAILED_COUNT failed SSH attempts today" | mail -s "SSH Security Alert" your@email.com
fi
EOF

chmod +x /opt/sbir-analytics/scripts/monitoring/ssh-monitor.sh
(crontab -l; echo "0 */6 * * * /opt/sbir-analytics/scripts/monitoring/ssh-monitor.sh") | crontab -
```

### 2. Monitor Docker Security

```bash
# Check for vulnerable images
docker scan sbir-analytics:prod || true

# View container security
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
```

## 📈 Performance Monitoring

### Query Neo4j Performance

```bash
# Check slow queries (if enabled)
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml exec neo4j \
  cat /logs/query.log | tail -20

# Check database stats
docker compose -f /opt/sbir-analytics/docker-compose.prod.yml exec neo4j \
  cypher-shell -u neo4j -p YOUR_PASSWORD \
  "CALL dbms.queryJmx('org.neo4j:*') YIELD attributes RETURN attributes"
```

### Monitor Pipeline Performance

Check execution times in Dagster UI:
1. Go to "Runs" tab
2. Sort by duration
3. Identify slow pipelines
4. Optimize based on logs

## 📱 Mobile Alerts

### UptimeRobot Mobile App

- Download UptimeRobot app (iOS/Android)
- Get push notifications on your phone

### Slack Mobile App

- Install Slack mobile app
- Enable notifications
- Get real-time alerts

## 🎛️ Dashboard Setup

### Create a Simple Status Page

```bash
# Create a status check script
cat > /opt/sbir-analytics/scripts/monitoring/status-page.sh <<'EOF'
#!/bin/bash
cat > /opt/sbir-analytics/status.html <<HTML
<!DOCTYPE html>
<html>
<head>
  <title>SBIR Analytics Status</title>
  <meta http-equiv="refresh" content="30">
  <style>
    body { font-family: Arial; max-width: 800px; margin: 50px auto; }
    .service { padding: 10px; margin: 10px 0; border-radius: 5px; }
    .up { background: #d4edda; color: #155724; }
    .down { background: #f8d7da; color: #721c24; }
  </style>
</head>
<body>
  <h1>SBIR Analytics Status</h1>
  <p>Last updated: $(date)</p>
  <div class="service $(docker ps | grep sbir-neo4j-prod | grep -q Up && echo up || echo down)">
    Neo4j: $(docker ps | grep sbir-neo4j-prod | grep -q Up && echo "✓ UP" || echo "✗ DOWN")
  </div>
  <div class="service $(docker ps | grep sbir-dagster-web-prod | grep -q Up && echo up || echo down)">
    Dagster Web: $(docker ps | grep sbir-dagster-web-prod | grep -q Up && echo "✓ UP" || echo "✗ DOWN")
  </div>
  <div class="service $(docker ps | grep sbir-dagster-daemon-prod | grep -q Up && echo up || echo down)">
    Dagster Daemon: $(docker ps | grep sbir-dagster-daemon-prod | grep -q Up && echo "✓ UP" || echo "✗ DOWN")
  </div>
  <p><small>Auto-refreshes every 30 seconds</small></p>
</body>
</html>
HTML
EOF

chmod +x /opt/sbir-analytics/scripts/monitoring/status-page.sh

# Generate every minute
(crontab -l; echo "* * * * * /opt/sbir-analytics/scripts/monitoring/status-page.sh") | crontab -

# Serve with nginx (if installed)
# ln -s /opt/sbir-analytics/status.html /var/www/html/status.html
```

## 🔧 Troubleshooting Monitoring

### Health Check Not Working

```bash
# Check if script is executable
ls -la /opt/sbir-analytics/scripts/monitoring/healthcheck.sh

# Run manually to see errors
bash -x /opt/sbir-analytics/scripts/monitoring/healthcheck.sh

# Check cron logs
grep CRON /var/log/syslog | tail -20
```

### Alerts Not Sending

```bash
# Test Slack webhook
curl -X POST -H 'Content-type: application/json' \
  --data '{"text":"Test alert"}' \
  "$SLACK_WEBHOOK"

# Check email configuration
echo "Test" | mail -s "Test" your@email.com
```

## 📚 Additional Resources

- [Docker Monitoring Best Practices](https://docs.docker.com/config/containers/logging/)
- [Grafana Documentation](https://grafana.com/docs/)
- [UptimeRobot Guide](https://uptimerobot.com/help/)
- [Dagster Monitoring](https://docs.dagster.io/concepts/ops-jobs-graphs/monitoring)

## 💡 Tips for Budget Instances

1. **Use lightweight monitoring**: Avoid resource-heavy solutions
2. **External monitoring**: Use free cloud services (UptimeRobot)
3. **Log rotation**: Prevent disk space issues
4. **Scheduled checks**: Every 5-15 minutes is sufficient
5. **Alert fatigue**: Set appropriate thresholds
6. **Resource limits**: Set Docker memory/CPU limits
7. **Off-peak maintenance**: Schedule intensive tasks carefully

---

Total cost for monitoring: **$0** (using free tiers)
Setup time: **30 minutes**
Maintenance: **Low** (mostly automated)
