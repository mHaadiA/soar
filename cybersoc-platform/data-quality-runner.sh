#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./normalize-source-types.sh
./capture-data-quality-snapshot.sh
./generate-parser-hardening-findings.sh
./run-parser-regression-check.sh
./generate-data-quality-report.sh >/tmp/cybersoc-data-quality-report-latest.log 2>&1 || true
