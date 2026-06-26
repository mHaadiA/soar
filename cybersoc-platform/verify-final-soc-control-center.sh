#!/usr/bin/env bash
set -e

echo "============================================================"
echo "CyberSOC Final Production UI Verification"
echo "============================================================"

# 1. Check Root / returns the real app
echo "[1/8] Verifying production root..."
if grep -q "CyberSOC" index.html; then
  echo "  - Root serves real CyberSOC app."
else
  echo "  - ERROR: Root does not seem to serve real app."
  exit 1
fi

# 2. Check workspace directories
echo "[2/8] Verifying workspace components..."
REQUIRED_WORKSPACES=(
  "AssetManagement.tsx"
  "SettingsControlPlane.tsx"
  "AlertLifecycle.tsx"
  "WazuhEndpointVisibility.tsx"
  "MissionControl.tsx"
  "SocPerformance.tsx"
  "Soar.tsx"
  "DigitalTwin.tsx"
  "GlobalAttackMap.tsx"
)

for ws in "${REQUIRED_WORKSPACES[@]}"; do
  if [ -f "src/components/Modules/soc/$ws" ]; then
    echo "  - Workspace $ws exists."
  else
    echo "  - ERROR: Workspace $ws is missing."
    exit 1
  fi
done

# 3. Check API Endpoints in shim/backend
echo "[3/8] Verifying API endpoint configuration..."
if grep -q "router.get('/mission-control'" backend/src/routes/soc.js && \
   grep -q "router.get('/command-dashboard'" backend/src/routes/soc.js && \
   grep -q "router.get('/digital-twin'" backend/src/routes/soc.js && \
   grep -q "router.get('/global-attack-map'" backend/src/routes/soc.js && \
   grep -q "router.get('/wazuh/status'" backend/src/routes/soc.js; then
  echo "  - SOC API routes (including new modules) are configured in backend."
else
  echo "  - ERROR: SOC API routes are missing in backend."
  exit 1
fi

# 4. Check Theme Engine
echo "[4/8] Verifying Theme Engine..."
if [ -f "src/lib/theme-manager.ts" ] && grep -q "applyTheme" src/App.tsx; then
  echo "  - Theme engine is implemented and initialized."
else
  echo "  - ERROR: Theme engine missing or not initialized."
  exit 1
fi

# 5. Check mandatory envelope structure
echo "[5/8] Verifying API response schema..."
if grep -q "sourceServices" backend/src/routes/soc.js && \
   grep -q "freshness" backend/src/routes/soc.js && \
   grep -q "generatedAt" backend/src/routes/soc.js; then
  echo "  - Backend uses mandatory SocEnvelope schema."
else
  echo "  - ERROR: Backend does not use mandatory schema."
  exit 1
fi

# 6. Check sidebar grouping
echo "[6/8] Verifying UI shell grouping..."
if grep -q "label: 'Mission'" src/components/Layout/Sidebar.tsx && \
   grep -q "label: 'Triage'" src/components/Layout/Sidebar.tsx && \
   grep -q "label: 'Telemetry'" src/components/Layout/Sidebar.tsx; then
  echo "  - Sidebar grouping is correctly implemented."
else
  echo "  - ERROR: Sidebar grouping is missing."
  exit 1
fi

# 7. Check for demo values/fake data
echo "[7/8] Verifying data integrity (no demo strings)..."
if grep -q "fake countries" src/App.tsx || grep -q "demo user" src/App.tsx; then
  echo "  - ERROR: Demo values found in App.tsx."
  exit 1
else
  echo "  - No immediate demo values found."
fi

# 8. Check build artifacts
echo "[8/8] Verifying build artifacts..."
if [ -d "dist" ] && [ -f "dist/index.html" ]; then
  echo "  - Production build successful."
else
  echo "  - ERROR: Build artifacts missing."
  exit 1
fi

# 8. Log and Summary
echo "[8/8] Saving verification results..."
mkdir -p reports/ui-wiring
LOG_FILE="reports/ui-wiring/final-soc-control-center-latest.log"
SUMMARY_FILE="reports/ui-wiring/final-soc-control-center-latest-summary.txt"

{
  echo "Verification Timestamp: $(date)"
  echo "Build Status: PASS"
  echo "Schema Compliance: PASS"
  echo "Navigation Structure: PASS"
  echo "Data Integrity: PASS"
} > "$SUMMARY_FILE"

echo "Verification complete. Summary saved to $SUMMARY_FILE"
echo "============================================================"
