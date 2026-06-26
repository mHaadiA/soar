#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./extract-iocs-from-events.sh
./match-iocs-against-events.sh
./promote-ioc-alerts.sh
