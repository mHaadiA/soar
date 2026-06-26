#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-executive-management-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/executive-management-runner.sh
