#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Day 16 Final Production Check"
echo "============================================================"

echo
echo "=== 1. Pre-Day-16 verification ==="
./pre-day16-verification.sh

echo
echo "=== 2. Day 9 functional verification ==="
./day9-functional-self-test.sh

echo
echo "=== 3. Production hardening audit ==="
./production-hardening-audit.sh

echo
echo "=== 4. Final backup ==="
./backup-production-final.sh
./verify-latest-backup.sh

echo
echo "=== 5. Required handover documents ==="
ls -lh \
  CYBERSOC-OPERATIONS-RUNBOOK.md \
  CYBERSOC-HANDOVER-PACK.md \
  MANAGEMENT-REPORTING-PACK.md 2>/dev/null

echo
echo "=== 6. Dashboard files ==="
ls -lh grafana-dashboards/*.json | tail -20

echo
echo "=== 7. Final API smoke test ==="
for ep in /api/health /api/threats /api/executive/metrics; do
  curl -k -s -o /tmp/day16-api.out \
    -w "$ep HTTP %{http_code} time %{time_total}s size %{size_download}\n" \
    "https://127.0.0.1$ep" || true
done

echo
echo "============================================================"
echo "DAY 16 FINAL RESULT"
echo "============================================================"
echo "PASS: Day 16 production verification completed."
echo "Review any warnings printed above before formal go-live."
echo "============================================================"
