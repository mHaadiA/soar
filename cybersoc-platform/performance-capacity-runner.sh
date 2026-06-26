#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./measure-api-latency.sh
./capture-performance-snapshot.sh
./verify-retention-performance.sh >/tmp/cybersoc-retention-performance-latest.log 2>&1 || true
./generate-capacity-forecast.sh
./generate-performance-actions.sh
./ensure-day29-performance-views.sh
./generate-performance-capacity-report.sh >/tmp/cybersoc-performance-capacity-report-latest.log 2>&1
