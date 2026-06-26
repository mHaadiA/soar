#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./run-backup-restore-drill.sh
./generate-dr-resilience-scorecard.sh
./generate-dr-actions.sh
./ensure-day28-dr-views.sh
./generate-dr-readiness-report.sh >/tmp/cybersoc-dr-readiness-latest.log 2>&1
