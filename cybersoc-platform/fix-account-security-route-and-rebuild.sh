#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
BACKUP_DIR="backups/account-security-route-fix-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/account-security-route-fix-$TS.log"
LATEST="$OUT_DIR/account-security-route-fix-latest.log"

exec > >(tee -a "$LOG") 2>&1

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "Fix Account Security route + rebuild backend/frontend"
echo "============================================================"

echo
echo "=== 1. Ensure backend account route exists ==="

mkdir -p backend/src/routes

if [ -f backend/src/routes/account.js ]; then
  cp backend/src/routes/account.js "$BACKUP_DIR/account.js.bak"
fi

cat > backend/src/routes/account.js <<'JS'
const express = require('express');
const bcrypt = require('bcryptjs');
const { Pool } = require('pg');

const router = express.Router();

const pool = new Pool({
  host: process.env.POSTGRES_HOST || process.env.DB_HOST || 'postgres',
  port: Number(process.env.POSTGRES_PORT || process.env.DB_PORT || 5432),
  user: process.env.POSTGRES_USER || process.env.DB_USER || 'cybersoc',
  password: process.env.POSTGRES_PASSWORD || process.env.DB_PASSWORD || 'cybersoc_password',
  database: process.env.POSTGRES_DB || process.env.DB_NAME || 'cybersoc_db',
});

function isStrongPassword(password) {
  if (typeof password !== 'string') return false;
  if (password.length < 12) return false;
  if (!/[a-z]/.test(password)) return false;
  if (!/[A-Z]/.test(password)) return false;
  if (!/[0-9]/.test(password)) return false;
  if (!/[^A-Za-z0-9]/.test(password)) return false;
  return true;
}

router.post('/change-password', async (req, res) => {
  const client = await pool.connect();

  try {
    const body = req.body || {};
    const email = String(body.email || '').trim().toLowerCase();
    const currentPassword = String(body.currentPassword || '');
    const newPassword = String(body.newPassword || '');
    const confirmPassword = String(body.confirmPassword || '');

    if (!email) {
      return res.status(400).json({ success: false, message: 'Email is required.' });
    }

    if (!currentPassword || !newPassword || !confirmPassword) {
      return res.status(400).json({
        success: false,
        message: 'Current password, new password, and confirmation are required.',
      });
    }

    if (newPassword !== confirmPassword) {
      return res.status(400).json({
        success: false,
        message: 'New password and confirmation do not match.',
      });
    }

    if (currentPassword === newPassword) {
      return res.status(400).json({
        success: false,
        message: 'New password must be different from the current password.',
      });
    }

    if (!isStrongPassword(newPassword)) {
      return res.status(400).json({
        success: false,
        message: 'Password must be at least 12 characters and include uppercase, lowercase, number, and symbol.',
      });
    }

    const userResult = await client.query(
      `
      select id, email, password_hash, status
      from users
      where lower(email) = lower($1)
      limit 1
      `,
      [email]
    );

    if (userResult.rowCount === 0) {
      return res.status(404).json({ success: false, message: 'User not found.' });
    }

    const user = userResult.rows[0];

    if (String(user.status || '').toLowerCase() !== 'active') {
      return res.status(403).json({ success: false, message: 'User account is not active.' });
    }

    const validCurrentPassword = await bcrypt.compare(currentPassword, user.password_hash || '');

    if (!validCurrentPassword) {
      return res.status(401).json({ success: false, message: 'Current password is incorrect.' });
    }

    const newHash = await bcrypt.hash(newPassword, 12);

    await client.query('begin');

    await client.query(
      `
      update users
      set password_hash = $1,
          updated_at = now()
      where id = $2
      `,
      [newHash, user.id]
    );

    await client.query(`
      create table if not exists soc_user_security_audit (
        id bigserial primary key,
        user_email text not null,
        event_type text not null,
        event_status text not null,
        source_ip text,
        user_agent text,
        created_at timestamptz not null default now()
      )
    `);

    await client.query(
      `
      insert into soc_user_security_audit (
        user_email,
        event_type,
        event_status,
        source_ip,
        user_agent
      )
      values ($1, 'password_change', 'success', $2, $3)
      `,
      [
        user.email,
        req.headers['x-forwarded-for'] || req.socket?.remoteAddress || null,
        req.headers['user-agent'] || null,
      ]
    );

    await client.query('commit');

    return res.json({
      success: true,
      message: 'Password changed successfully. Please sign out and sign in again.',
      generatedAt: new Date().toISOString(),
      data: {
        email: user.email,
        requireRelogin: true,
      },
    });
  } catch (err) {
    try {
      await client.query('rollback');
    } catch (_) {}

    console.error('change-password failed:', err);

    return res.status(500).json({
      success: false,
      message: 'Password change failed.',
    });
  } finally {
    client.release();
  }
});

module.exports = router;
JS

node -c backend/src/routes/account.js
echo "Account route syntax OK."

echo
echo "=== 2. Mount /api/account route before backend 404 handler ==="

python3 - <<'PY'
from pathlib import Path
import re
import shutil

candidates = [
    Path("backend/src/server.js"),
    Path("backend/src/app.js"),
    Path("backend/src/index.js"),
]

target = None
for p in candidates:
    if p.exists():
        txt = p.read_text(errors="ignore")
        if "express()" in txt or "Route not found" in txt or "app.use" in txt:
            target = p
            break

if target is None:
    raise SystemExit("ERROR: Could not find backend Express entrypoint.")

text = target.read_text()
original = text

print(f"Backend entrypoint: {target}")

if "routes/account" not in text:
    lines = text.splitlines()
    insert_at = 0
    for i, line in enumerate(lines):
        if line.strip().startswith("const ") and "require(" in line:
            insert_at = i + 1
    lines.insert(insert_at, "const accountRoutes = require('./routes/account');")
    text = "\n".join(lines) + "\n"

mount_line = "app.use('/api/account', accountRoutes);"

if mount_line not in text:
    # Best place: before generic 404 / route-not-found handler.
    patterns = [
        r"\n\s*app\.use\(\s*\([^)]*req[^)]*res[^)]*\)\s*=>\s*\{[\s\S]*?Route not found",
        r"\n\s*app\.use\(\s*\([^)]*req[^)]*res[^)]*next[^)]*\)\s*=>\s*\{",
        r"\n\s*app\.use\(\s*\([^)]*req[^)]*res[^)]*\)\s*=>\s*\{",
    ]

    inserted = False

    for pat in patterns:
        m = re.search(pat, text)
        if m:
            text = text[:m.start()] + "\n" + mount_line + "\n" + text[m.start():]
            inserted = True
            break

    if not inserted:
        # Fallback: after express.json middleware.
        m = re.search(r"app\.use\(express\.json\([^)]*\)\);", text)
        if m:
            text = text[:m.end()] + "\n" + mount_line + text[m.end():]
            inserted = True

    if not inserted:
        # Final fallback: after const app = express...
        m = re.search(r"const\s+app\s*=\s*express\(\)\s*;?", text)
        if m:
            text = text[:m.end()] + "\n" + mount_line + text[m.end():]
            inserted = True

    if not inserted:
        raise SystemExit(f"ERROR: Could not safely insert app.use mount into {target}")

if text != original:
    backup = Path("backups") / f"{target.name}.before-account-route"
    backup.parent.mkdir(exist_ok=True)
    backup.write_text(original)
    target.write_text(text)
    print(f"Mounted /api/account in {target}")
else:
    print("/api/account already mounted.")

print()
print("Relevant backend lines:")
for i, line in enumerate(text.splitlines(), start=1):
    if "accountRoutes" in line or "/api/account" in line or "Route not found" in line:
        print(f"{i}: {line}")
PY

echo
echo "=== 3. Ensure Settings has Account Security component ==="

if [ ! -f src/components/Modules/soc/ChangePasswordCard.tsx ]; then
  echo "ERROR: ChangePasswordCard.tsx does not exist."
  echo "Re-run the earlier add-settings-password-change script first."
  exit 1
fi

python3 - <<'PY'
from pathlib import Path
import os
import re

component = Path("src/components/Modules/soc/ChangePasswordCard.tsx")

candidates = []
for p in Path("src").rglob("*.tsx"):
    if p.name == "ChangePasswordCard.tsx":
        continue

    text = p.read_text(errors="ignore")
    score = 0

    if "settings" in p.name.lower():
        score += 80
    if "Settings" in text:
        score += 25
    if "Settings and Configuration" in text:
        score += 30
    if "settings_configuration" in text:
        score += 30
    if "Wazuh" in text or "Grafana" in text or "Retention" in text:
        score += 8
    if "return (" in text:
        score += 10

    if score:
        candidates.append((score, p, text))

candidates.sort(key=lambda x: (-x[0], str(x[1])))

Path("reports/ui-wiring").mkdir(parents=True, exist_ok=True)
with open("reports/ui-wiring/settings-component-candidates-latest.txt", "w") as f:
    for score, p, _ in candidates[:40]:
        f.write(f"{score:4d} {p}\n")

target = None
for score, p, text in candidates:
    if "ChangePasswordCard" in text:
        target = p
        break

if target is None:
    for score, p, text in candidates:
        if "settings" in p.name.lower() or "settings_configuration" in text or "Settings and Configuration" in text:
            target = p
            break

if target is None:
    print("WARNING: Could not find Settings component. See reports/ui-wiring/settings-component-candidates-latest.txt")
    raise SystemExit(0)

text = target.read_text()
original = text

rel = os.path.relpath(component, target.parent).replace("\\", "/")
if rel.endswith(".tsx"):
    rel = rel[:-4]
if not rel.startswith("."):
    rel = "./" + rel

import_line = f"import ChangePasswordCard from '{rel}';"

if "ChangePasswordCard" not in text:
    lines = text.splitlines()
    insert_at = 0
    for i, line in enumerate(lines):
        if line.strip().startswith("import "):
            insert_at = i + 1
    lines.insert(insert_at, import_line)
    text = "\n".join(lines)

if "<ChangePasswordCard" not in text:
    # Inject inside first JSX wrapper.
    patterns = [
        r"(return\s*\(\s*<main[^>]*>)",
        r"(return\s*\(\s*<section[^>]*>)",
        r"(return\s*\(\s*<div[^>]*>)",
        r"(return\s*\(\s*<>[\s]*)",
    ]

    inserted = False
    for pat in patterns:
        if re.search(pat, text):
            text = re.sub(pat, r"\1\n      <ChangePasswordCard />", text, count=1)
            inserted = True
            break

    if not inserted:
        print(f"WARNING: Could not auto-inject into {target}. Manually add <ChangePasswordCard />.")
        raise SystemExit(0)

if text != original:
    backup = Path("backups") / f"{target.name}.before-account-security"
    backup.parent.mkdir(exist_ok=True)
    backup.write_text(original)
    target.write_text(text)
    print(f"Injected Account Security into {target}")
else:
    print(f"Account Security already present in {target}")

PY

echo
echo "=== 4. Confirm source references ==="
grep -Rni "Account Security\|ChangePasswordCard\|Change Password" src backend/src | head -80 || true

echo
echo "=== 5. Build frontend and run backend tests ==="

npm run build

(
  cd backend
  npm test
)

echo
echo "=== 6. Rebuild and recreate backend + frontend images ==="
echo "Important: using --build, not only --force-recreate."

$COMPOSE up -d --build backend frontend

echo "Waiting for backend/frontend..."
sleep 15

echo
echo "=== 7. Verify password endpoint via HTTPS ==="

curl -k -s -o /tmp/change-password-check.out \
  -w "POST /api/account/change-password HTTP %{http_code}\n" \
  -H 'Content-Type: application/json' \
  -d '{}' \
  https://127.0.0.1/api/account/change-password || true

echo "--- body ---"
cat /tmp/change-password-check.out || true
echo

echo
echo "=== 8. Verify running frontend contains Account Security ==="

docker exec cybersoc-platform-frontend-1 sh -lc '
grep -Rni "Account Security\|Change Password" /usr/share/nginx/html 2>/dev/null | head -50 || true
'

echo
echo "=== 9. Show backend account route inside running container ==="

docker exec cybersoc-platform-backend-1 sh -lc '
grep -Rni "api/account\|accountRoutes\|change-password" /app /usr/src/app 2>/dev/null | head -80 || true
'

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Done."
echo "Expected endpoint result for empty payload: HTTP 400 with Email is required."
echo "If you still see HTTP 404, paste this log:"
echo "$LATEST"
echo "============================================================"
