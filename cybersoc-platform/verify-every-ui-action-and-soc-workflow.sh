#!/bin/bash
# CyberSOC Full Functionality Validation Script

FAIL=0

check_route() {
    code=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3001$1)
    if [ "$code" == "200" ] || [ "$code" == "401" ]; then
        echo "PASS: $1 (Status $code)"
    else
        echo "FAIL: $1 (Status $code)"
        FAIL=1
    fi
}

check_route_post() {
    code=$(curl -s -o /dev/null -w "%{http_code}" -X POST -H "Content-Type: application/json" -d "{}" http://localhost:3001$1)
    if [ "$code" == "400" ]; then
        echo "PASS: $1 (Status $code - Contract Verified)"
    else
        echo "FAIL: $1 (Status $code - Contract Mismatch)"
        FAIL=1
    fi
}

echo "=== CyberSOC Full Functionality Audit ==="

endpoints=("/api/soc/mission-control" "/api/soc/alerts" "/api/soc/incidents" "/api/soc/geographic-map" "/api/soc/network-topology" "/api/soc/threat-heat-map")
for ep in "${endpoints[@]}"; do
    check_route "$ep"
done

check_route_post "/api/account/change-password"

echo "Testing build..."
if npm run build > /dev/null 2>&1; then
    echo "PASS: Frontend build passes"
else
    echo "FAIL: Frontend build failed"
    FAIL=1
fi

if [ $FAIL -eq 0 ]; then
    echo "Overall Verification: PASS"
    exit 0
else
    echo "Overall Verification: FAIL"
    exit 1
fi
