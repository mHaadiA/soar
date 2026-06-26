#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./run-detection-qa-tests.sh
./update-mitre-coverage.sh
./generate-detection-qa-findings.sh
./generate-detection-qa-report.sh >/tmp/cybersoc-detection-qa-report-latest.log 2>&1 || true
