#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./update-production-source-health.sh 2>/dev/null || true
./capture-soc-kpi-snapshot.sh
./update-soc-sla-monitoring.sh
./create-daily-operations-log.sh "Automated SOC Operations" "SOC Automation"
