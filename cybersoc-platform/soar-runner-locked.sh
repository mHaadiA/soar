#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-soar-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/soar-runner.sh
