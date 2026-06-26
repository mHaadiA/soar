#!/usr/bin/env bash
set -e

EMAIL="$1"
FULL_NAME="$2"
ROLE="$3"
PASSWORD="$4"
DEPARTMENT="${5:-SOC}"
TITLE="${6:-SOC User}"

if [ -z "$EMAIL" ] || [ -z "$FULL_NAME" ] || [ -z "$ROLE" ] || [ -z "$PASSWORD" ]; then
  echo "Usage: ./create-soc-user.sh email 'Full Name' role password department title"
  echo "Allowed practical roles: admin, analyst, responder, hunter, executive"
  exit 1
fi

HASH=$(docker exec cybersoc-platform-backend-1 node - "$PASSWORD" <<'NODE'
const bcrypt = require('bcryptjs');
const password = process.argv[2];
bcrypt.hash(password, 12).then(hash => console.log(hash));
NODE
)

cd /home/sajjad/cybersoc-platform

docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml \
  exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<SQL
insert into users (
  id,
  email,
  password_hash,
  full_name,
  department,
  title,
  role,
  status,
  created_at,
  updated_at
)
values (
  'USER-' || md5('$EMAIL'),
  '$EMAIL',
  '$HASH',
  '$FULL_NAME',
  '$DEPARTMENT',
  '$TITLE',
  '$ROLE',
  'active',
  now(),
  now()
)
on conflict (email) do update set
  password_hash = excluded.password_hash,
  full_name = excluded.full_name,
  department = excluded.department,
  title = excluded.title,
  role = excluded.role,
  status = 'active',
  updated_at = now();

select
  id,
  email,
  full_name,
  department,
  title,
  role,
  status,
  created_at,
  updated_at
from users
where email = '$EMAIL';
SQL
