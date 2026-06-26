#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-promote-identity-alerts.lock"

flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/promote-identity-alerts.sh
