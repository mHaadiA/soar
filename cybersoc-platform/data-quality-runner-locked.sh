#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-data-quality-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/data-quality-runner.sh
