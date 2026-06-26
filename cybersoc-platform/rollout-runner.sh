#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./sync-rollout-log-sources.sh 2>/dev/null || true
./validate-rollout-wave.sh WAVE-01-CRITICAL-NETWORK 2>/dev/null || true
./validate-rollout-wave.sh WAVE-02-IDENTITY-ENDPOINTS 2>/dev/null || true
./update-production-source-health.sh 2>/dev/null || true
./capture-soc-kpi-snapshot.sh 2>/dev/null || true
