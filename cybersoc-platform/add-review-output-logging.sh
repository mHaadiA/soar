#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

echo "============================================================"
echo "Add review output logging to CyberSOC UI wiring scripts"
echo "============================================================"

patch_script() {
  SCRIPT="$1"

  if [ ! -f "$SCRIPT" ]; then
    echo "SKIP: $SCRIPT not found"
    return 0
  fi

  cp "$SCRIPT" "$SCRIPT.bak.$(date +%F-%H%M%S)"

  python3 - "$SCRIPT" <<'PY'
from pathlib import Path
import sys

script = Path(sys.argv[1])
text = script.read_text()

marker = "# CYBERSOC_REVIEW_LOGGING_BEGIN"

if marker in text:
    print(f"Already patched: {script}")
    raise SystemExit(0)

needle = "cd /home/sajjad/cybersoc-platform\n"

if needle not in text:
    print(f"Could not find cd marker in {script}")
    raise SystemExit(1)

block = r'''
# CYBERSOC_REVIEW_LOGGING_BEGIN
REVIEW_DIR="/home/sajjad/cybersoc-platform/reports/ui-wiring"
mkdir -p "$REVIEW_DIR"

REVIEW_SCRIPT_NAME="$(basename "$0" .sh)"
REVIEW_TS="$(date +%F-%H%M%S)"
REVIEW_LOG="$REVIEW_DIR/${REVIEW_SCRIPT_NAME}-${REVIEW_TS}.log"
REVIEW_LATEST="$REVIEW_DIR/${REVIEW_SCRIPT_NAME}-latest.log"
REVIEW_SUMMARY="$REVIEW_DIR/${REVIEW_SCRIPT_NAME}-${REVIEW_TS}-summary.txt"
REVIEW_LATEST_SUMMARY="$REVIEW_DIR/${REVIEW_SCRIPT_NAME}-latest-summary.txt"

finish_review_log() {
  RC=$?

  {
    echo
    echo "============================================================"
    echo "SCRIPT REVIEW OUTPUT SUMMARY"
    echo "============================================================"
    echo "Script: $0"
    echo "Exit code: $RC"
    echo "Started log: $REVIEW_LOG"
    echo "Latest log: $REVIEW_LATEST"
    echo "Summary file: $REVIEW_SUMMARY"
    echo "Completed at: $(date)"
    echo
    echo "Last 120 lines of output:"
    echo "------------------------------------------------------------"
    tail -n 120 "$REVIEW_LOG" 2>/dev/null || true
    echo "------------------------------------------------------------"
  } > "$REVIEW_SUMMARY"

  cp "$REVIEW_LOG" "$REVIEW_LATEST" 2>/dev/null || true
  cp "$REVIEW_SUMMARY" "$REVIEW_LATEST_SUMMARY" 2>/dev/null || true

  echo
  echo "============================================================"
  echo "Review output saved"
  echo "============================================================"
  echo "Full log: $REVIEW_LOG"
  echo "Latest log: $REVIEW_LATEST"
  echo "Summary: $REVIEW_SUMMARY"
  echo "Latest summary: $REVIEW_LATEST_SUMMARY"
  echo "============================================================"

  exit "$RC"
}

trap finish_review_log EXIT

exec > >(tee -a "$REVIEW_LOG") 2>&1

echo "============================================================"
echo "CyberSOC script review logging enabled"
echo "============================================================"
echo "Script: $0"
echo "Log file: $REVIEW_LOG"
echo "Started at: $(date)"
echo "============================================================"
# CYBERSOC_REVIEW_LOGGING_END

'''

text = text.replace(needle, needle + block, 1)
script.write_text(text)
print(f"Patched: {script}")
PY

  bash -n "$SCRIPT"
  echo "OK syntax: $SCRIPT"
}

patch_script wire-cybersoc-frontend-complete.sh
patch_script verify-complete-ui-wiring.sh
patch_script publish-ui-scorecards.sh
patch_script apply-frontend-ui-bridge.sh

echo
echo "=== Create review output helper ==="

cat > show-ui-wiring-review-output.sh <<'SHOW'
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
SHOW

chmod +x show-ui-wiring-review-output.sh

echo
echo "============================================================"
echo "Logging patch completed."
echo "============================================================"
echo "Next run:"
echo "./wire-cybersoc-frontend-complete.sh"
echo
echo "Then review:"
echo "./show-ui-wiring-review-output.sh"
echo "============================================================"
