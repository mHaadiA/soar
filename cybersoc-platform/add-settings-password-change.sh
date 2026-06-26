#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
BACKUP_DIR="backups/settings-password-change-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/settings-password-change-$TS.log"
LATEST="$OUT_DIR/settings-password-change-latest.log"

exec > >(tee -a "$LOG") 2>&1

echo "============================================================"
echo "Add Settings-based password change"
echo "============================================================"

echo
echo "=== 1. Create backend account route ==="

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

function publicError(message) {
  return { success: false, message };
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
      return res.status(400).json(publicError('Email is required.'));
    }

    if (!currentPassword || !newPassword || !confirmPassword) {
      return res.status(400).json(publicError('Current password, new password, and confirmation are required.'));
    }

    if (newPassword !== confirmPassword) {
      return res.status(400).json(publicError('New password and confirmation do not match.'));
    }

    if (currentPassword === newPassword) {
      return res.status(400).json(publicError('New password must be different from the current password.'));
    }

    if (!isStrongPassword(newPassword)) {
      return res.status(400).json(publicError('Password must be at least 12 characters and include uppercase, lowercase, number, and symbol.'));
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
      return res.status(404).json(publicError('User not found.'));
    }

    const user = userResult.rows[0];

    if (String(user.status || '').toLowerCase() !== 'active') {
      return res.status(403).json(publicError('User account is not active.'));
    }

    const ok = await bcrypt.compare(currentPassword, user.password_hash || '');

    if (!ok) {
      return res.status(401).json(publicError('Current password is incorrect.'));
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

echo "Created backend/src/routes/account.js"

echo
echo "=== 2. Mount backend route if possible ==="

python3 - <<'PY'
from pathlib import Path
import re

candidates = [
    Path("backend/src/server.js"),
    Path("backend/src/app.js"),
    Path("backend/src/index.js"),
]

mounted = False

for p in candidates:
    if not p.exists():
        continue

    text = p.read_text()
    original = text

    if "routes/account" in text or "/api/account" in text:
        print(f"Already mounted in {p}")
        mounted = True
        break

    if "require(" in text and "express" in text:
        # Insert require near other route requires.
        lines = text.splitlines()
        insert_idx = 0
        for i, line in enumerate(lines):
            if "require(" in line:
                insert_idx = i + 1

        lines.insert(insert_idx, "const accountRoutes = require('./routes/account');")
        text = "\n".join(lines) + "\n"

        # Insert app.use after json middleware if possible, otherwise after app creation.
        if "app.use(express.json" in text:
            text = re.sub(
                r"(app\.use\(express\.json\([^)]*\)\);)",
                r"\1\napp.use('/api/account', accountRoutes);",
                text,
                count=1,
            )
        elif "const app = express()" in text:
            text = text.replace(
                "const app = express()",
                "const app = express()\napp.use('/api/account', accountRoutes);",
                1,
            )
        elif "const app = express();" in text:
            text = text.replace(
                "const app = express();",
                "const app = express();\napp.use('/api/account', accountRoutes);",
                1,
            )
        else:
            print(f"Could not safely find app mount location in {p}")
            continue

        if text != original:
            backup = Path("backups") / f"{p.name}.before-account-route"
            backup.parent.mkdir(exist_ok=True)
            backup.write_text(original)
            p.write_text(text)
            print(f"Mounted /api/account in {p}")
            mounted = True
            break

if not mounted:
    print("WARNING: Could not auto-mount backend route.")
    print("Manually add this to your backend app file:")
    print("  const accountRoutes = require('./routes/account');")
    print("  app.use('/api/account', accountRoutes);")
PY

echo
echo "=== 3. Create Settings password change React component ==="

mkdir -p src/components/Modules/soc

cat > src/components/Modules/soc/ChangePasswordCard.tsx <<'TSX'
import { useState } from 'react';

type ChangePasswordState = {
  email: string;
  currentPassword: string;
  newPassword: string;
  confirmPassword: string;
};

export default function ChangePasswordCard() {
  const [form, setForm] = useState<ChangePasswordState>({
    email: '',
    currentPassword: '',
    newPassword: '',
    confirmPassword: '',
  });

  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const [ok, setOk] = useState(false);

  function update<K extends keyof ChangePasswordState>(key: K, value: ChangePasswordState[K]) {
    setForm((prev) => ({ ...prev, [key]: value }));
  }

  async function submit() {
    setBusy(true);
    setMessage('');
    setOk(false);

    try {
      const response = await fetch('/api/account/change-password', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        credentials: 'include',
        body: JSON.stringify(form),
      });

      const data = await response.json().catch(() => ({}));

      if (!response.ok || !data.success) {
        throw new Error(data.message || 'Password change failed.');
      }

      setOk(true);
      setMessage(data.message || 'Password changed successfully. Please sign out and sign in again.');
      setForm((prev) => ({
        ...prev,
        currentPassword: '',
        newPassword: '',
        confirmPassword: '',
      }));
    } catch (err) {
      setOk(false);
      setMessage(err instanceof Error ? err.message : 'Password change failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="rounded-2xl border border-white/10 bg-slate-950/40 p-5 shadow-xl">
      <div className="mb-4">
        <p className="text-xs uppercase tracking-[0.22em] text-cyan-300">Account Security</p>
        <h3 className="mt-2 text-xl font-semibold text-white">Change Password</h3>
        <p className="mt-1 text-sm text-slate-400">
          Change your own CyberSOC password. The backend verifies your current password and stores only a bcrypt hash.
        </p>
      </div>

      <div className="grid gap-3 md:grid-cols-2">
        <label className="text-sm text-slate-300">
          Account email
          <input
            className="mt-1 w-full rounded-xl border border-white/10 bg-slate-900 px-3 py-2 text-white outline-none focus:border-cyan-400"
            value={form.email}
            onChange={(e) => update('email', e.target.value)}
            placeholder="you@example.com"
            autoComplete="username"
          />
        </label>

        <label className="text-sm text-slate-300">
          Current password
          <input
            className="mt-1 w-full rounded-xl border border-white/10 bg-slate-900 px-3 py-2 text-white outline-none focus:border-cyan-400"
            type="password"
            value={form.currentPassword}
            onChange={(e) => update('currentPassword', e.target.value)}
            autoComplete="current-password"
          />
        </label>

        <label className="text-sm text-slate-300">
          New password
          <input
            className="mt-1 w-full rounded-xl border border-white/10 bg-slate-900 px-3 py-2 text-white outline-none focus:border-cyan-400"
            type="password"
            value={form.newPassword}
            onChange={(e) => update('newPassword', e.target.value)}
            autoComplete="new-password"
          />
        </label>

        <label className="text-sm text-slate-300">
          Confirm new password
          <input
            className="mt-1 w-full rounded-xl border border-white/10 bg-slate-900 px-3 py-2 text-white outline-none focus:border-cyan-400"
            type="password"
            value={form.confirmPassword}
            onChange={(e) => update('confirmPassword', e.target.value)}
            autoComplete="new-password"
          />
        </label>
      </div>

      <div className="mt-4 rounded-xl border border-white/10 bg-slate-900/70 p-3 text-xs text-slate-400">
        Password policy: minimum 12 characters with uppercase, lowercase, number, and symbol.
      </div>

      {message ? (
        <div
          className={`mt-4 rounded-xl border px-3 py-2 text-sm ${
            ok
              ? 'border-emerald-400/30 bg-emerald-500/10 text-emerald-200'
              : 'border-red-400/30 bg-red-500/10 text-red-200'
          }`}
        >
          {message}
        </div>
      ) : null}

      <div className="mt-5 flex flex-wrap gap-3">
        <button
          type="button"
          onClick={submit}
          disabled={busy}
          className="rounded-xl bg-cyan-400 px-4 py-2 text-sm font-bold text-slate-950 disabled:cursor-not-allowed disabled:opacity-50"
        >
          {busy ? 'Changing...' : 'Change password'}
        </button>

        <button
          type="button"
          className="rounded-xl border border-white/10 bg-slate-900 px-4 py-2 text-sm text-slate-200"
          onClick={() => {
            setForm({
              email: form.email,
              currentPassword: '',
              newPassword: '',
              confirmPassword: '',
            });
            setMessage('');
            setOk(false);
          }}
        >
          Clear
        </button>
      </div>
    </section>
  );
}
TSX

echo "Created src/components/Modules/soc/ChangePasswordCard.tsx"

echo
echo "=== 4. Try to inject component into Settings module ==="

python3 - <<'PY'
from pathlib import Path
import os

candidates = []
for p in Path("src").rglob("*.tsx"):
    name = p.name.lower()
    text = p.read_text(errors="ignore")
    if "settings" in name or "Settings" in text:
        if "ChangePasswordCard" not in text:
            candidates.append(p)

preferred = [
    Path("src/components/Modules/soc/Settings.tsx"),
    Path("src/components/Modules/soc/SettingsConfiguration.tsx"),
    Path("src/components/Modules/Settings.tsx"),
    Path("src/components/Settings.tsx"),
]

target = None
for p in preferred:
    if p.exists():
        target = p
        break

if target is None and candidates:
    target = candidates[0]

if target is None:
    print("WARNING: Could not find a Settings TSX file to auto-inject.")
    print("Manually import and render:")
    print("  import ChangePasswordCard from './ChangePasswordCard';")
    print("  <ChangePasswordCard />")
    raise SystemExit(0)

text = target.read_text()
original = text

rel = os.path.relpath("src/components/Modules/soc/ChangePasswordCard.tsx", target.parent)
rel = rel.replace("\\", "/").replace(".tsx", "")
if not rel.startswith("."):
    rel = "./" + rel

import_line = f"import ChangePasswordCard from '{rel}';"

if "ChangePasswordCard" not in text:
    # Add import after last import.
    lines = text.splitlines()
    insert_at = 0
    for i, line in enumerate(lines):
        if line.strip().startswith("import "):
            insert_at = i + 1
    lines.insert(insert_at, import_line)
    text = "\n".join(lines)

if "<ChangePasswordCard" not in text:
    # Safe-ish injection: add immediately after the first opening section/div in returned JSX.
    markers = [
        "<section",
        "<main",
        "<div",
        "<>",
    ]

    inserted = False
    for marker in markers:
      idx = text.find(marker)
      if idx >= 0:
          end = text.find(">", idx)
          if end >= 0:
              text = text[: end + 1] + "\n      <ChangePasswordCard />\n" + text[end + 1 :]
              inserted = True
              break

    if not inserted:
        print(f"WARNING: Found {target}, but could not safely inject component.")
        print(f"Manually render <ChangePasswordCard /> inside {target}")

if text != original:
    backup = Path("backups") / f"{target.name}.before-change-password-card"
    backup.parent.mkdir(exist_ok=True)
    backup.write_text(original)
    target.write_text(text)
    print(f"Injected ChangePasswordCard into {target}")
else:
    print(f"No Settings injection change needed in {target}")
PY

echo
echo "=== 5. Build frontend and test backend route syntax ==="

node -c backend/src/routes/account.js

npm run build

echo
echo "=== 6. Run backend tests ==="

(
  cd backend
  npm test
)

echo
echo "=== 7. Recreate frontend and backend containers ==="

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  up -d --force-recreate backend frontend

echo "Waiting for services..."
sleep 10

echo
echo "=== 8. Verify endpoint is reachable ==="

curl -k -s -o /tmp/change-password-check.out \
  -w "POST /api/account/change-password HTTP %{http_code}\n" \
  -H 'Content-Type: application/json' \
  -d '{}' \
  https://127.0.0.1/api/account/change-password || true

cat /tmp/change-password-check.out || true
echo

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Settings password-change patch completed."
echo "Open Settings and look for Account Security / Change Password."
echo "Review log: $LATEST"
echo "============================================================"
