#!/bin/bash
#
# Health Check Script for SBIR Analytics
#
# This script checks the health of all services and sends alerts if something is wrong.
# Can be run as a cron job for continuous monitoring.
#
# Usage:
#   ./healthcheck.sh [--slack-webhook URL] [--email ADDRESS]
#

set -euo pipefail

# Configuration
APP_DIR="${APP_DIR:-/opt/sbir-analytics}"
COMPOSE_FILE="$APP_DIR/docker-compose.prod.yml"
LOG_FILE="${LOG_FILE:-/var/log/sbir-healthcheck.log}"

# Alert configuration (optional)
SLACK_WEBHOOK="${SLACK_WEBHOOK:-}"
EMAIL_TO="${EMAIL_TO:-}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Logging
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Check if service is running and healthy
check_service() {
    local service_name=$1
    local status=$(docker compose -f "$COMPOSE_FILE" ps -q "$service_name" 2>/dev/null)

    if [ -z "$status" ]; then
        echo "DOWN"
        return 1
    fi

    local health=$(docker inspect --format='{{.State.Health.Status}}' "$status" 2>/dev/null || echo "unknown")

    if [ "$health" = "healthy" ] || [ "$health" = "unknown" ]; then
        echo "UP"
        return 0
    else
        echo "UNHEALTHY"
        return 1
    fi
}

# Check disk space
check_disk_space() {
    local usage=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')
    if [ "$usage" -gt 90 ]; then
        echo "CRITICAL"
        return 2
    elif [ "$usage" -gt 80 ]; then
        echo "WARNING"
        return 1
    else
        echo "OK"
        return 0
    fi
}

# Check memory usage
check_memory() {
    local usage=$(free | awk 'NR==2 {printf "%.0f", $3/$2*100}')
    if [ "$usage" -gt 95 ]; then
        echo "CRITICAL"
        return 2
    elif [ "$usage" -gt 85 ]; then
        echo "WARNING"
        return 1
    else
        echo "OK"
        return 0
    fi
}

# Send Slack alert
send_slack_alert() {
    local message=$1
    if [ -n "$SLACK_WEBHOOK" ]; then
        curl -X POST -H 'Content-type: application/json' \
            --data "{\"text\":\"🚨 SBIR Analytics Alert: $message\"}" \
            "$SLACK_WEBHOOK" 2>/dev/null || true
    fi
}

# Send email alert
send_email_alert() {
    local subject=$1
    local message=$2
    if [ -n "$EMAIL_TO" ] && command -v mail &> /dev/null; then
        echo "$message" | mail -s "$subject" "$EMAIL_TO" || true
    fi
}

# Main health check
main() {
    log "Starting health check..."

    local issues=()
    local warnings=()

    # Check services
    services=("neo4j" "dagster-webserver" "dagster-daemon")

    for service in "${services[@]}"; do
        status=$(check_service "$service" || true)
        if [ "$status" = "UP" ]; then
            log "✓ $service: ${GREEN}$status${NC}"
        else
            log "✗ $service: ${RED}$status${NC}"
            issues+=("$service is $status")
        fi
    done

    # Check disk space
    disk_status=$(check_disk_space || true)
    disk_usage=$(df -h / | awk 'NR==2 {print $5}')
    if [ "$disk_status" = "OK" ]; then
        log "✓ Disk space: ${GREEN}$disk_usage${NC}"
    elif [ "$disk_status" = "WARNING" ]; then
        log "⚠ Disk space: ${YELLOW}$disk_usage${NC}"
        warnings+=("Disk space at $disk_usage")
    else
        log "✗ Disk space: ${RED}$disk_usage${NC}"
        issues+=("Disk space critical: $disk_usage")
    fi

    # Check memory
    mem_status=$(check_memory || true)
    mem_usage=$(free | awk 'NR==2 {printf "%.0f%%", $3/$2*100}')
    if [ "$mem_status" = "OK" ]; then
        log "✓ Memory: ${GREEN}$mem_usage${NC}"
    elif [ "$mem_status" = "WARNING" ]; then
        log "⚠ Memory: ${YELLOW}$mem_usage${NC}"
        warnings+=("Memory usage at $mem_usage")
    else
        log "✗ Memory: ${RED}$mem_usage${NC}"
        issues+=("Memory critical: $mem_usage")
    fi

    # Check if Dagster UI is accessible
    if curl -sf http://localhost:3000/server_info > /dev/null 2>&1; then
        log "✓ Dagster UI: ${GREEN}accessible${NC}"
    else
        log "✗ Dagster UI: ${RED}not accessible${NC}"
        issues+=("Dagster UI not accessible")
    fi

    # Check Neo4j connectivity
    neo4j_status=$(docker compose -f "$COMPOSE_FILE" exec -T neo4j \
        cypher-shell -u neo4j -p "${NEO4J_PASSWORD:-password}" "RETURN 1;" 2>/dev/null && echo "OK" || echo "FAIL")

    if [ "$neo4j_status" = "OK" ]; then
        log "✓ Neo4j: ${GREEN}connected${NC}"
    else
        log "✗ Neo4j: ${RED}connection failed${NC}"
        issues+=("Neo4j connection failed")
    fi

    # Send alerts if there are issues
    if [ ${#issues[@]} -gt 0 ]; then
        alert_message="Critical issues detected:\n$(printf '%s\n' "${issues[@]}")"
        log "ALERT: $alert_message"
        send_slack_alert "$alert_message"
        send_email_alert "SBIR Analytics - Critical Alert" "$alert_message"
        exit 1
    elif [ ${#warnings[@]} -gt 0 ]; then
        warning_message="Warnings detected:\n$(printf '%s\n' "${warnings[@]}")"
        log "WARNING: $warning_message"
        exit 0
    else
        log "All checks passed ✓"
        exit 0
    fi
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --slack-webhook)
            SLACK_WEBHOOK="$2"
            shift 2
            ;;
        --email)
            EMAIL_TO="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--slack-webhook URL] [--email ADDRESS]"
            exit 1
            ;;
    esac
done

main
