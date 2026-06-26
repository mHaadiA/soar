#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./enrich-fortinet-events.sh
./enrich-waf-events.sh
