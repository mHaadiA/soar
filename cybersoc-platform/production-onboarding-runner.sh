#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./update-production-source-health.sh
./update-endpoint-heartbeat.sh 2>/dev/null || true
./vulnerability-management-runner.sh 2>/dev/null || true
./threat-intel-runner.sh 2>/dev/null || true
./soar-runner-locked.sh 2>/dev/null || true
