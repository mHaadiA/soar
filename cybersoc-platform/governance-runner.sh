#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./capture-soc-kpi-snapshot.sh 2>/dev/null || true
./update-soc-sla-monitoring.sh 2>/dev/null || true
./generate-audit-evidence-pack.sh "Automated SOC Governance" "SOC Automation" >/tmp/cybersoc-audit-evidence-latest.log 2>&1 || true
