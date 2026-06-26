#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-alert-tuning-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/alert-tuning-runner.sh
