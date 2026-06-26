#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

MISP_URL="${MISP_URL:-https://127.0.0.1:8443}"
MISP_API_KEY="${MISP_API_KEY:-}"

if [ -z "$MISP_API_KEY" ]; then
  echo "MISP_API_KEY is not configured. Skipping MISP pull."
  exit 0
fi

mkdir -p imports/threat-intel

OUT="imports/threat-intel/misp-iocs-$(date +%Y%m%d-%H%M%S).csv"

echo "indicator_type,indicator_value,source_name,source_reference,threat_actor,malware_family,campaign_name,tlp,confidence,severity,expiry_days,tags" > "$OUT"

curl -k -s \
  -H "Authorization: $MISP_API_KEY" \
  -H "Accept: application/json" \
  -H "Content-Type: application/json" \
  "$MISP_URL/attributes/restSearch/json" \
  -d '{"returnFormat":"json","type":["ip-src","ip-dst","domain","url","sha256","md5"],"to_ids":true}' \
  | python3 - "$OUT" <<'PY'
import csv, json, sys

out = sys.argv[1]
data = json.load(sys.stdin)

attrs = data.get("response", {}).get("Attribute", [])
if isinstance(data.get("response"), list):
    attrs = []
    for item in data["response"]:
        attrs.extend(item.get("Attribute", []))

def map_type(t):
    return {
        "ip-src": "ip",
        "ip-dst": "ip",
        "domain": "domain",
        "url": "url",
        "sha256": "hash",
        "md5": "hash",
    }.get(t, "unknown")

with open(out, "a", newline="") as f:
    writer = csv.writer(f)
    for a in attrs:
        t = map_type(a.get("type", ""))
        v = a.get("value", "")
        if not v or t == "unknown":
            continue
        writer.writerow([
            t,
            v,
            "Local MISP",
            a.get("uuid", ""),
            "",
            "",
            "",
            "amber",
            80,
            "high",
            30,
            "misp,to_ids"
        ])
PY

./import-iocs-csv.sh "$OUT"

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
update soc_ti_sources
set
  integration_status = 'active',
  api_key_configured = true,
  last_sync_at = now(),
  updated_at = now()
where id = 'TI-MISP-LOCAL';

select * from soc_ti_sources where id = 'TI-MISP-LOCAL';
SQL
