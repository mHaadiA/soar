#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/ui-wiring"
BACKUP_DIR="backups/account-security-force-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/account-security-force-$TS.log"
LATEST="$OUT_DIR/account-security-force-latest.log"
CANDIDATES="$OUT_DIR/account-security-settings-candidates-latest.txt"

exec > >(tee -a "$LOG") 2>&1

echo "============================================================"
echo "Force add Account Security to real Settings workspace"
echo "============================================================"

echo
echo "=== 1. Confirm current files ==="

find src -iname '*Settings*.tsx' -o -iname '*settings*.tsx' | sort || true

echo
echo "=== 2. Ensure ChangePasswordCard exists ==="

mkdir -p src/components/Modules/soc

if [ ! -f src/components/Modules/soc/ChangePasswordCard.tsx ]; then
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
          Change your CyberSOC password. The backend verifies your current password and stores only a bcrypt hash.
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
fi

echo "ChangePasswordCard is present."

echo
echo "=== 3. Find best Settings component and inject card ==="

python3 - <<'PY'
from pathlib import Path
import os
import re

root = Path(".")
component = Path("src/components/Modules/soc/ChangePasswordCard.tsx")

candidates = []

for p in Path("src").rglob("*.tsx"):
    if p.name == "ChangePasswordCard.tsx":
        continue

    text = p.read_text(errors="ignore")
    name = p.name.lower()
    score = 0

    if "settings" in name:
        score += 50
    if "Settings" in text:
        score += 20
    if "Settings and Configuration" in text:
        score += 30
    if "settings_configuration" in text:
        score += 30
    if "Retention" in text or "Grafana" in text or "Wazuh" in text:
        score += 10
    if "return (" in text:
        score += 10
    if "ChangePasswordCard" in text:
        score += 100

    if score > 0:
        candidates.append((score, p, text))

candidates.sort(key=lambda x: (-x[0], str(x[1])))

Path("reports/ui-wiring").mkdir(parents=True, exist_ok=True)
with open("reports/ui-wiring/account-security-settings-candidates-latest.txt", "w") as f:
    for score, p, _ in candidates[:30]:
        f.write(f"{score:4d} {p}\n")

print("Top candidates:")
for score, p, _ in candidates[:12]:
    print(f"{score:4d} {p}")

target = None
for score, p, text in candidates:
    if p.name == "ChangePasswordCard.tsx":
        continue
    if "Settings" in p.name or "settings" in p.name.lower() or "settings_configuration" in text or "Settings and Configuration" in text:
        target = p
        break

if target is None:
    raise SystemExit("ERROR: Could not identify a Settings component. See reports/ui-wiring/account-security-settings-candidates-latest.txt")

print(f"Selected Settings component: {target}")

text = target.read_text()
original = text

backup_dir = Path(os.environ.get("BACKUP_DIR", "backups/account-security-force-manual"))
backup_dir.mkdir(parents=True, exist_ok=True)
(backup_dir / f"{target.name}.bak").write_text(original)

# Determine relative import path.
rel = os.path.relpath(component, target.parent).replace("\\", "/")
rel = rel[:-4] if rel.endswith(".tsx") else rel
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

# If already rendered, no need.
if "<ChangePasswordCard" not in text:
    # Preferred: place after WorkspaceHeader if present.
    m = re.search(r"(<WorkspaceHeader[\s\S]*?/>)", text)
    if m:
        end = m.end()
        text = text[:end] + "\n      <ChangePasswordCard />" + text[end:]
    else:
        # Insert immediately inside first returned wrapper tag.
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
            raise SystemExit(f"ERROR: Could not safely inject JSX into {target}. Add <ChangePasswordCard /> manually.")

target.write_text(text)
print(f"Injected ChangePasswordCard into {target}")
PY

echo
echo "=== 4. Show where Account Security is now referenced ==="

grep -Rni "Account Security\|ChangePasswordCard" src | head -50 || true

echo
echo "=== 5. Build frontend ==="

npm run build

echo
echo "=== 6. Recreate frontend and backend ==="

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
echo "=== 7. Verify running frontend contains Account Security ==="

docker exec cybersoc-platform-frontend-1 sh -lc '
grep -Rni "Account Security\|Change Password" /usr/share/nginx/html 2>/dev/null | head -20 || true
'

echo
echo "=== 8. Verify password endpoint responds ==="

curl -k -s -o /tmp/account-security-endpoint.out \
  -w "POST /api/account/change-password HTTP %{http_code}\n" \
  -H 'Content-Type: application/json' \
  -d '{}' \
  https://127.0.0.1/api/account/change-password || true

cat /tmp/account-security-endpoint.out || true
echo

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo "Open Settings and look for: Account Security / Change Password"
echo "Review log: $LATEST"
echo "Candidates file: $CANDIDATES"
echo "============================================================"
