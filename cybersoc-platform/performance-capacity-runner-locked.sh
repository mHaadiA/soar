#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-performance-capacity-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/performance-capacity-runner.sh
