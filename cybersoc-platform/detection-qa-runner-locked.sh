#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-detection-qa-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/detection-qa-runner.sh
