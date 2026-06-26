#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-promote-incidents.lock"

flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/promote-incidents.sh
