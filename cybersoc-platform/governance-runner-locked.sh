#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-governance-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/governance-runner.sh
