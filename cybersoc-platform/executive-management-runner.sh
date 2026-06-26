#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./ensure-day26-compliance-views.sh
./create-executive-review-cycle.sh "CyberSOC Monthly Executive Review"
./update-soc-sla-monitoring.sh
./generate-executive-scorecards.sh
./generate-sla-scorecards.sh
./generate-management-decisions.sh
./ensure-day27-executive-views.sh
./generate-executive-management-pack.sh "CyberSOC Monthly Executive Management Pack" >/tmp/cybersoc-exec-management-pack-latest.log 2>&1
