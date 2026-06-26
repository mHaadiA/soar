#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-steady-state-soc-runner.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/steady-state-soc-runner.sh
