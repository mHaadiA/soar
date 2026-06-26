#!/usr/bin/env bash
set -e

LOCK_FILE="/tmp/cybersoc-production-onboarding.lock"
flock -n "$LOCK_FILE" /home/sajjad/cybersoc-platform/production-onboarding-runner.sh
