#!/bin/bash
echo "=== SIEMSoar API Diagnostic ==="
echo ""
echo "1. Docker Containers Status:"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo ""
echo "2. Testing Wazuh API endpoints:"
for port in 55000 55001; do
    echo -n "  http://localhost:$port - "
    curl -s -o /dev/null -w "%{http_code}" http://localhost:$port/ 2>/dev/null || echo "Failed"
    echo ""
done
echo ""
echo "3. Testing Elasticsearch endpoints:"
for port in 9200 9201; do
    echo -n "  http://localhost:$port - "
    curl -s -o /dev/null -w "%{http_code}" http://localhost:$port/ 2>/dev/null || echo "Failed"
    echo ""
done
echo ""
echo "4. Testing TheHive endpoints:"
for port in 9000 9001; do
    echo -n "  http://localhost:$port - "
    curl -s -o /dev/null -w "%{http_code}" http://localhost:$port/ 2>/dev/null || echo "Failed"
    echo ""
done
echo ""
echo "5. Container IP Addresses:"
docker inspect $(docker ps -q) 2>/dev/null | grep -E '"Name"|"IPAddress"' | head -20
