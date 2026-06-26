#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-promote-enriched-alerts.lock"

flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/promote-enriched-alerts.sh
