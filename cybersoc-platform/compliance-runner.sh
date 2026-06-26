#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./collect-compliance-evidence.sh
./generate-compliance-gaps.sh
./generate-regulator-ready-report.sh "CyberSOC Automated Compliance Status Report" >/tmp/cybersoc-regulator-report-latest.log 2>&1 || true
