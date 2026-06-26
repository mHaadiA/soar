#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

sql_escape() {
  printf "%s" "$1" | sed "s/'/''/g"
}

insert_measurement() {
  local endpoint="$1"
  local http_code="$2"
  local connect_ms="$3"
  local ttfb_ms="$4"
  local total_ms="$5"
  local response_bytes="$6"
  local status="$7"
  local notes="$8"

  local safe_endpoint safe_notes
  safe_endpoint=$(sql_escape "$endpoint")
  safe_notes=$(sql_escape "$notes")

  $COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<SQL
insert into soc_api_latency_measurements (
  id,
  measured_at,
  endpoint,
  http_code,
  connect_ms,
  ttfb_ms,
  total_ms,
  response_bytes,
  latency_status,
  notes,
  created_at
)
values (
  'API-LAT-' || md5('$safe_endpoint' || '-' || now()::text),
  now(),
  '$safe_endpoint',
  nullif('$http_code','')::integer,
  nullif('$connect_ms','')::numeric,
  nullif('$ttfb_ms','')::numeric,
  nullif('$total_ms','')::numeric,
  nullif('$response_bytes','')::bigint,
  '$status',
  '$safe_notes',
  now()
);
SQL
}

echo "============================================================"
echo "CyberSOC API Latency Measurement"
echo "============================================================"

AUTH_HEADER=()
if [ -n "${TOKEN:-}" ]; then
  AUTH_HEADER=(-H "Authorization: Bearer $TOKEN")
fi

for ep in \
  /api/health \
  /api/threats \
  /api/executive/metrics \
  /api/integrations
do
  echo
  echo "=== Measuring $ep ==="

  set +e
  OUT=$(curl -k -s -o /tmp/day29-api-body.out \
    -w "%{http_code} %{time_connect} %{time_starttransfer} %{time_total} %{size_download}" \
    "${AUTH_HEADER[@]}" \
    "https://127.0.0.1$ep")
  RC=$?
  set -e

  read -r HTTP_CODE TIME_CONNECT TIME_TTFB TIME_TOTAL SIZE_DOWNLOAD <<< "$OUT"

  CONNECT_MS=$(awk -v v="$TIME_CONNECT" 'BEGIN { printf "%.2f", v * 1000 }')
  TTFB_MS=$(awk -v v="$TIME_TTFB" 'BEGIN { printf "%.2f", v * 1000 }')
  TOTAL_MS=$(awk -v v="$TIME_TOTAL" 'BEGIN { printf "%.2f", v * 1000 }')

  if [ "$RC" -ne 0 ]; then
    STATUS="failed"
    NOTES="curl failed with rc=$RC"
  elif [ "$HTTP_CODE" -ge 200 ] && [ "$HTTP_CODE" -lt 300 ] && awk -v t="$TIME_TOTAL" 'BEGIN { exit !(t <= 2.0) }'; then
    STATUS="normal"
    NOTES="Endpoint healthy and within 2 seconds."
  elif [ "$HTTP_CODE" -ge 200 ] && [ "$HTTP_CODE" -lt 300 ]; then
    STATUS="slow"
    NOTES="Endpoint returned success but exceeded 2 seconds."
  elif [ "$HTTP_CODE" -eq 401 ]; then
    STATUS="auth_required"
    NOTES="Endpoint requires token. Set TOKEN environment variable for authenticated latency test."
  else
    STATUS="attention"
    NOTES="Unexpected HTTP status or response."
  fi

  echo "HTTP=$HTTP_CODE connect_ms=$CONNECT_MS ttfb_ms=$TTFB_MS total_ms=$TOTAL_MS bytes=$SIZE_DOWNLOAD status=$STATUS"

  insert_measurement "$ep" "$HTTP_CODE" "$CONNECT_MS" "$TTFB_MS" "$TOTAL_MS" "$SIZE_DOWNLOAD" "$STATUS" "$NOTES"
done

echo
echo "=== Latest API latency measurements ==="

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select
  measured_at,
  endpoint,
  http_code,
  connect_ms,
  ttfb_ms,
  total_ms,
  response_bytes,
  latency_status,
  notes
from soc_api_latency_measurements
order by measured_at desc
limit 20;
SQL
