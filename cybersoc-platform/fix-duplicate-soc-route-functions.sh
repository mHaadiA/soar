#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
FILE="backend/src/routes/soc.js"
BACKUP_DIR="backups/duplicate-soc-route-functions-$TS"
mkdir -p "$BACKUP_DIR"

echo "============================================================"
echo "Fix duplicate function declarations in backend/src/routes/soc.js"
echo "============================================================"

if [ ! -f "$FILE" ]; then
  echo "ERROR: $FILE not found"
  exit 1
fi

cp "$FILE" "$BACKUP_DIR/soc.js.bak"

echo
echo "=== 1. Show duplicate function declarations before patch ==="

node - <<'NODE'
const fs = require('fs');
const file = 'backend/src/routes/soc.js';
const text = fs.readFileSync(file, 'utf8');

const regex = /^(async\s+)?function\s+([A-Za-z_$][A-Za-z0-9_$]*)\s*\(/gm;
const seen = new Map();

let match;
while ((match = regex.exec(text)) !== null) {
  const name = match[2];
  const line = text.slice(0, match.index).split('\n').length;
  if (!seen.has(name)) seen.set(name, []);
  seen.get(name).push(line);
}

let found = false;
for (const [name, lines] of seen.entries()) {
  if (lines.length > 1) {
    found = true;
    console.log(`${name}: ${lines.join(', ')}`);
  }
}

if (!found) {
  console.log('No duplicate top-level function declarations found.');
}
NODE

echo
echo "=== 2. Rename older duplicate declarations and keep latest implementation ==="

node - <<'NODE'
const fs = require('fs');

const file = 'backend/src/routes/soc.js';
let text = fs.readFileSync(file, 'utf8');

const regex = /^(async\s+)?function\s+([A-Za-z_$][A-Za-z0-9_$]*)\s*\(/gm;
const matches = [];

let match;
while ((match = regex.exec(text)) !== null) {
  const name = match[2];
  const line = text.slice(0, match.index).split('\n').length;
  const nameStart = match.index + match[0].indexOf(name);
  const nameEnd = nameStart + name.length;

  matches.push({
    name,
    line,
    index: match.index,
    nameStart,
    nameEnd,
  });
}

const byName = new Map();
for (const item of matches) {
  if (!byName.has(item.name)) byName.set(item.name, []);
  byName.get(item.name).push(item);
}

const edits = [];

for (const [name, items] of byName.entries()) {
  if (items.length <= 1) continue;

  // Keep latest declaration. This preserves the newly appended Gemini implementation.
  const keep = items[items.length - 1];

  items.slice(0, -1).forEach((item, idx) => {
    const newName = `${name}__duplicate_${idx + 1}`;
    edits.push({
      start: item.nameStart,
      end: item.nameEnd,
      value: newName,
      line: item.line,
      oldName: name,
      newName,
      keptLine: keep.line,
    });
  });
}

if (edits.length === 0) {
  console.log('No edits required.');
  process.exit(0);
}

edits.sort((a, b) => b.start - a.start);

for (const edit of edits) {
  text = text.slice(0, edit.start) + edit.value + text.slice(edit.end);
}

fs.writeFileSync(file, text);

console.log('Renamed older duplicate function declarations:');
for (const edit of edits.reverse()) {
  console.log(`line ${edit.line}: ${edit.oldName} -> ${edit.newName}; kept latest ${edit.oldName} at line ${edit.keptLine}`);
}
NODE

echo
echo "=== 3. Show duplicate function declarations after patch ==="

node - <<'NODE'
const fs = require('fs');
const file = 'backend/src/routes/soc.js';
const text = fs.readFileSync(file, 'utf8');

const regex = /^(async\s+)?function\s+([A-Za-z_$][A-Za-z0-9_$]*)\s*\(/gm;
const seen = new Map();

let match;
while ((match = regex.exec(text)) !== null) {
  const name = match[2];
  const line = text.slice(0, match.index).split('\n').length;
  if (!seen.has(name)) seen.set(name, []);
  seen.get(name).push(line);
}

let found = false;
for (const [name, lines] of seen.entries()) {
  if (lines.length > 1) {
    found = true;
    console.log(`${name}: ${lines.join(', ')}`);
  }
}

if (!found) {
  console.log('No duplicate top-level function declarations found.');
}
NODE

echo
echo "=== 4. Syntax check ==="
node -c "$FILE"

echo
echo "=== 5. Run targeted failing tests ==="
cd backend

BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npx jest src/routes/soc.test.js src/server.test.js --runInBand

echo
echo "=== 6. Run full backend tests ==="
BASELINE_BROWSER_MAPPING_IGNORE_OLD_DATA=true \
BROWSERSLIST_IGNORE_OLD_DATA=true \
npm test

echo
echo "============================================================"
echo "Duplicate SOC route function fix completed."
echo "Backup saved in: $BACKUP_DIR"
echo "============================================================"
