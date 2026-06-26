# Remaining Configuration Actions

Backup path: `./backups/soc_ui_realdata_fix_20260619_091534`

## Required Before Production
- Rotate default Wazuh credentials. `wazuh-wui:wazuh-wui` is development-only.
- Move all production credentials to managed secrets or protected `.env` storage.
- Enforce authenticated RBAC for alert investigation and incident creation outside localhost/bootstrap workflows.

## GeoIP
- Mount GeoLite2 City MMDB at `/opt/siem-soar/runtime/geo/GeoLite2-City.mmdb` or `/usr/share/GeoIP/GeoLite2-City.mmdb`.
- Install/include `geoip2` in the backend image if map plotting is required.
- Use `scripts/configure_geolocation.sh` with an existing MMDB, or set `MAXMIND_LICENSE_KEY` before download.

## Telemetry
- Current attack-map telemetry contains internal IP events only. Forward firewall, WAF, VPN, and internet-edge syslog to UDP/TCP 5514 to populate public IP threat telemetry.
- SLA metrics remain null until workflow timestamps are recorded for detection, acknowledgement, response, and closure.

## Verification Commands
- `curl -skS -i http://127.0.0.1/api/soc/performance`
- `curl -skS -i http://127.0.0.1/api/soc/digital-twin`
- `curl -skS -i http://127.0.0.1/api/soc/geolocation/status`
- `curl -skS -i http://127.0.0.1/api/soc/attack-map`
- `curl -skS -i http://127.0.0.1/api/alerts?limit=5`
- `curl -skS -i http://127.0.0.1/api/integrations/status`
- `docker exec cybersoc-platform-backend-1 sh -lc 'curl -sk -u "$WAZUH_API_USER:$WAZUH_API_PASSWORD" "$WAZUH_API_URL/security/user/authenticate?raw=true" | head -c 80'`
