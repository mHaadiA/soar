#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-rollout-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/rollout-runner.sh
