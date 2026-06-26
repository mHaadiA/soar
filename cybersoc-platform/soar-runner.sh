#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

./generate-soar-recommendations.sh
./create-soar-executions.sh
./generate-containment-exports.sh
