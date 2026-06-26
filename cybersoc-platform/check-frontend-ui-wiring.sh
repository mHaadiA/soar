#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "CyberSOC Frontend UI Wiring Check"
echo "============================================================"

echo
echo "=== 1. Frontend source locations ==="
find . -maxdepth 4 -type f \( \
  -name "*.tsx" -o \
  -name "*.ts" -o \
  -name "*.jsx" -o \
  -name "*.js" \
\) | grep -Ei 'frontend|src|app|pages|routes|components' | head -100

echo
echo "=== 2. Search frontend for Day 20-29 dashboard labels ==="
grep -RniE \
  "Day 20|Day 21|Day 23|Day 24|Day 25|Day 26|Day 27|Day 28|Day 29|Compliance Evidence|Detection QA|Data Quality|DR Resilience|Performance|Capacity|Executive Management|Rollout|Governance" \
  frontend src app packages 2>/dev/null || true

echo
echo "=== 3. Search frontend API calls ==="
grep -RniE \
  "/api/health|/api/threats|/api/executive|/api/metrics|/api/alerts|/api/integrations|fetch\\(|axios|apiClient" \
  frontend src app packages 2>/dev/null | head -200 || true

echo
echo "=== 4. Search frontend sidebar/menu definitions ==="
grep -RniE \
  "Command Center|Executive Dashboard|Compliance Center|Reports|Settings|sidebar|navigation|modules|menu|routes" \
  frontend src app packages 2>/dev/null | head -200 || true

echo
echo "=== 5. Check built frontend container nginx and static bundle ==="
docker exec cybersoc-platform-frontend-1 sh -lc '
echo "--- nginx files ---"
find /usr/share/nginx/html -maxdepth 2 -type f | head -50

echo
echo "--- Search built JS for Day 20-29 terms ---"
grep -RniE "Day 25|Day 26|Day 27|Day 28|Day 29|Compliance Evidence|DR Resilience|Performance|Data Quality|Detection QA|Rollout" /usr/share/nginx/html 2>/dev/null | head -100 || true
'

echo
echo "=== 6. Current API values used by this screen ==="
for ep in /api/health /api/threats /api/executive/metrics /api/integrations; do
  echo
  echo "--- $ep ---"
  curl -k -s -o /tmp/ui-wire.out \
    -w "HTTP %{http_code} | %{time_total}s | %{size_download} bytes\n" \
    "https://127.0.0.1$ep" || true
  head -c 500 /tmp/ui-wire.out || true
  echo
done

echo
echo "============================================================"
echo "INTERPRETATION"
echo "============================================================"
echo "If Step 2 returns no Day 20-29 labels, the new work is NOT wired into this frontend UI."
echo "If Step 5 returns no Day 20-29 labels, the deployed frontend bundle also does NOT contain those modules."
echo "Grafana dashboards can still be correct separately."
echo "============================================================"
