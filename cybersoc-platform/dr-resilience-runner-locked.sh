#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-dr-resilience-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/dr-resilience-runner.sh
