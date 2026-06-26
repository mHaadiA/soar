#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-compliance-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/compliance-runner.sh
