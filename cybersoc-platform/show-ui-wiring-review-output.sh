#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

REVIEW_DIR="reports/ui-wiring"

echo "============================================================"
echo "CyberSOC UI Wiring Review Output"
echo "============================================================"

echo
echo "=== Latest review files ==="
ls -lh "$REVIEW_DIR" 2>/dev/null | tail -30 || true

echo
echo "=== Latest summaries ==="
for f in \
  "$REVIEW_DIR/wire-cybersoc-frontend-complete-latest-summary.txt" \
  "$REVIEW_DIR/verify-complete-ui-wiring-latest-summary.txt" \
  "$REVIEW_DIR/publish-ui-scorecards-latest-summary.txt" \
  "$REVIEW_DIR/apply-frontend-ui-bridge-latest-summary.txt"
do
  echo
  echo "------------------------------------------------------------"
  echo "$f"
  echo "------------------------------------------------------------"
  if [ -f "$f" ]; then
    cat "$f"
  else
    echo "Not found yet."
  fi
done

echo
echo "=== Most recent full logs ==="
find "$REVIEW_DIR" -maxdepth 1 -type f -name "*.log" -printf "%T@ %p\n" 2>/dev/null | sort -nr | head -10 | cut -d' ' -f2-

echo
echo "============================================================"
echo "Open or share these files for review:"
echo "$REVIEW_DIR/wire-cybersoc-frontend-complete-latest.log"
echo "$REVIEW_DIR/wire-cybersoc-frontend-complete-latest-summary.txt"
echo "$REVIEW_DIR/verify-complete-ui-wiring-latest.log"
echo "$REVIEW_DIR/verify-complete-ui-wiring-latest-summary.txt"
echo "============================================================"
