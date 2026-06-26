#!/bin/bash

echo "========================================="
echo "SIEMSoar UI - Complete Verification"
echo "========================================="
echo ""

# Check all page components exist
echo "📁 Checking page components..."
cd src/pages

pages=("Dashboard.tsx" "Alerts.tsx" "Cases.tsx" "ComplianceReports.tsx" "ThreatIntel.tsx" "Agents.tsx" "Realtime.tsx")
all_exist=true

for page in "${pages[@]}"; do
    if [ -f "$page" ]; then
        size=$(wc -l < "$page")
        echo "  ✅ $page ($size lines)"
    else
        echo "  ❌ $page MISSING"
        all_exist=false
    fi
done

echo ""
echo "🔧 Checking services..."
cd ~/cybersoc-platform/worldclass-siem-frontend/src/services

services=("wazuh-api.ts" "thehive-api.ts" "siemsoar-api.ts")
for service in "${services[@]}"; do
    if [ -f "$service" ]; then
        echo "  ✅ $service"
    else
        echo "  ⚠️  $service not found (optional)"
    fi
done

echo ""
echo "🌐 Checking server status..."
if pgrep -f "vite" > /dev/null; then
    echo "  ✅ Vite server is running"
    echo "  📍 Access URLs:"
    echo "     - http://localhost:3002"
    echo "     - http://10.50.35.186:3002"
else
    echo "  ❌ Vite server is NOT running"
    echo "  Run: npm run dev -- --host 0.0.0.0 --port 3002"
fi

echo ""
echo "========================================="
echo "✅ Verification complete!"
echo "========================================="
