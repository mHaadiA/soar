#!/usr/bin/env bash
# Upload the CyberSOC project (+ subprojects) to github.com/mHaadiA/soar
# Safe by design: relies on /home/sajjad/.gitignore and aborts if any secret is staged.
set -euo pipefail

HOME_DIR="/home/sajjad"
REMOTE="git@github.com:mHaadiA/soar.git"
BRANCH="main"
cd "$HOME_DIR"

# --- 1) Move nested .git dirs aside so subproject files upload as real files ---
echo "==> Disabling nested .git dirs (restored automatically at exit)..."
[ -d cybersoc-platform/.git ] && mv cybersoc-platform/.git cybersoc-platform/.gitbak || true
[ -d cybersoc-platform/wazuh-docker/.git ] && mv cybersoc-platform/wazuh-docker/.git cybersoc-platform/wazuh-docker/.gitbak || true

restore() {
  echo "==> Restoring nested .git dirs..."
  [ -d cybersoc-platform/.gitbak ] && mv cybersoc-platform/.gitbak cybersoc-platform/.git || true
  [ -d cybersoc-platform/wazuh-docker/.gitbak ] && mv cybersoc-platform/wazuh-docker/.gitbak cybersoc-platform/wazuh-docker/.git || true
}
trap restore EXIT

# --- 2) Init repo + identity ---
echo "==> git init..."
git init -b "$BRANCH" >/dev/null 2>&1 || { git init >/dev/null; git checkout -b "$BRANCH" 2>/dev/null || true; }
git config user.name  "sajjadghani80"
git config user.email "sajjadghani.sg@gmail.com"

# --- 3) Stage (honors .gitignore: no node_modules/backups/.env/.gitbak/etc) ---
echo "==> Staging files..."
git add -A
STAGED="$(git diff --cached --name-only)"
echo "    Staged file count: $(printf '%s\n' "$STAGED" | grep -c . || true)"

# --- 4) SAFETY GATE: abort if anything sensitive slipped in ---
echo "==> Safety scan..."
BAD="$(printf '%s\n' "$STAGED" | grep -Ei '(^|/)(\.ssh/|\.bash_history|\.git-credentials|\.gitconfig$|\.claude\.json|\.claude/)|id_ed25519|id_rsa|\.pem$|\.key$|\.p12$|\.pfx$|\.keystore$' || true)"
ENVBAD="$(printf '%s\n' "$STAGED" | grep -Ei '(^|/)\.env(\.[a-z0-9_]+)?$' | grep -vi '\.env\.example$' || true)"
KEYHDR="$(git diff --cached -G'BEGIN (OPENSSH|RSA|EC|DSA|PGP) PRIVATE KEY' --name-only || true)"
if [ -n "$BAD$ENVBAD$KEYHDR" ]; then
  echo "!!! ABORT — sensitive content detected, nothing pushed:"
  [ -n "$BAD$ENVBAD" ] && printf '    %s\n' $BAD $ENVBAD
  [ -n "$KEYHDR" ] && echo "    private-key material in: $KEYHDR"
  exit 1
fi
echo "    OK — no secrets staged. Largest staged files:"
git diff --cached --name-only -z | xargs -0 du -h 2>/dev/null | sort -rh | head -8 | sed 's/^/      /' || true

# --- 5) Commit ---
echo "==> Commit..."
git commit -q -m "Initial commit: CyberSOC SOAR platform (frontend, backend, subprojects)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>" || echo "    (nothing new to commit)"

# --- 6) Push via SSH ---
echo "==> Pushing to $REMOTE ($BRANCH)..."
git remote remove origin 2>/dev/null || true
git remote add origin "$REMOTE"
git push -u origin "$BRANCH"

echo "==> DONE. View at https://github.com/mHaadiA/soar"
