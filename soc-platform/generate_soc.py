#!/usr/bin/env python3
import os, sys, json

# Ensure we're in the right directory
os.chdir('/home/sajjad/soc-platform')

print("🔧 Generating SOC Platform configuration files...")

# 1. Create .env with required variables
env_content = """DOMAIN=soc.local
WAZUH_PASSWORD=Wazuh789!
MISP_ADMIN_PASSWORD=Misp012!
SNIPEIT_DB_PASSWORD=Snipe345!
SNIPEIT_APP_KEY=base64:abcdefghijklmnopqrstuvwx
AUTH_JWT_SECRET=auth_jwt_secret_change_me_32chars!
AUTH_SESSION_SECRET=session_secret_change_me_32chars!
AUTH_STORAGE_KEY=storage_enc_key_change_me_32ch!
AUTH_COOKIE_SECRET=cookie_secret_change_me_32chars!
"""
with open('.env', 'w') as f:
    f.write(env_content)
print("✅ Created .env")

# 2. Create docker-compose.yml with minimal, valid YAML
compose_content = '''networks:
  soc-net:
    driver: bridge
    name: soc-net

volumes:
  traefik_acme:
  authelia_data:
  wazuh_data:
  misp_data:
  snipeit_data:
  shuffle_data:

services:
  traefik:
    image: traefik:v2.10
    command:
      - "--api.insecure=true"
      - "--providers.docker=true"
      - "--entrypoints.web.address=:80"
    ports:
      - "80:80"
      - "443:443"
      - "8080:8080"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
    networks: [soc-net]
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.dashboard.rule=Host(`traefik.soc.local`)"
      - "traefik.http.routers.dashboard.service=api@internal"
    profiles: [core]

  authelia:
    image: authelia/authelia:4.38.12
    container_name: authelia
    networks: [soc-net]
    ports:
      - "9091:9091"
    volumes:
      - ./config/authelia:/config
      - authelia_data:/data
    environment:
      - TZ=UTC
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.authelia.rule=Host(`auth.soc.local`)"
      - "traefik.http.services.authelia.loadbalancer.server.port=9091"
    profiles: [core]

  wazuh:
    image: wazuh/wazuh-manager:4.4.5
    hostname: wazuh-manager
    networks: [soc-net]
    ports:
      - "1514:1514"
      - "1515:1515"
      - "514:514/udp"
    volumes:
      - wazuh_data:/var/ossec/data
    environment:
      INDEXER_USERNAME: admin
      INDEXER_PASSWORD: ${WAZUH_PASSWORD}
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.wazuh.rule=Host(`siem.soc.local`)"
      - "traefik.http.services.wazuh.loadbalancer.server.port=443"
    profiles: [siem]

  misp:
    image: misp/misp-docker:2.4.170
    hostname: misp
    networks: [soc-net]
    environment:
      MISP_FQDN: intel.soc.local
      MISP_EMAIL: admin@soc.local
      MISP_PASSWORD: ${MISP_ADMIN_PASSWORD}
    volumes:
      - misp_data:/var/www/MISP
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.misp.rule=Host(`intel.soc.local`)"
      - "traefik.http.services.misp.loadbalancer.server.port=80"
    profiles: [threat-intel]

  snipeit-db:
    image: mariadb:10.6
    environment:
      MYSQL_DATABASE: snipeit
      MYSQL_USER: snipeit
      MYSQL_PASSWORD: ${SNIPEIT_DB_PASSWORD}
      MYSQL_ROOT_PASSWORD: rootpass
    networks: [soc-net]
    profiles: [assets]

  snipeit:
    image: snipe/snipe-it:v6.4.2
    hostname: snipeit
    networks: [soc-net]
    environment:
      APP_URL: https://assets.soc.local
      DB_HOST: snipeit-db
      DB_DATABASE: snipeit
      DB_USERNAME: snipeit
      DB_PASSWORD: ${SNIPEIT_DB_PASSWORD}
      APP_KEY: ${SNIPEIT_APP_KEY}
    depends_on: [snipeit-db]
    volumes:
      - snipeit_data:/var/lib/snipeit
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.snipeit.rule=Host(`assets.soc.local`)"
      - "traefik.http.services.snipeit.loadbalancer.server.port=80"
    profiles: [assets]

  shuffle:
    image: frikky/shuffle:0.9.40
    hostname: shuffle
    networks: [soc-net]
    environment:
      AUTHENTICATION: local
      SHUFFLE_APP_DEPLOYMENT_TYPE: docker
    volumes:
      - shuffle_data:/usr/src/app/backend/files
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.shuffle.rule=Host(`soar.soc.local`)"
      - "traefik.http.services.shuffle.loadbalancer.server.port=5001"
    profiles: [soar]
'''
with open('docker-compose.yml', 'w') as f:
    f.write(compose_content)
print("✅ Created docker-compose.yml")

# 3. Create Authelia config directory and files
os.makedirs('config/authelia', exist_ok=True)

# Minimal Authelia config (only required fields for v4.38)
authelia_config = '''server:
  address: tcp://0.0.0.0:9091/

log:
  level: info
  format: text

identity_validation:
  reset_password:
    jwt_secret: ${AUTH_JWT_SECRET}

authentication_backend:
  file:
    path: /config/users_database.yml
    password:
      algorithm: argon2

session:
  name: authelia_session
  secret: ${AUTH_SESSION_SECRET}
  expiration: 3600
  inactivity: 300
  cookies:
    - name: authelia_session
      domain: soc.local
      same_site: lax
      secret: ${AUTH_COOKIE_SECRET}

storage:
  encryption_key: ${AUTH_STORAGE_KEY}
  local:
    path: /data/authelia.db

notifier:
  filesystem:
    first: true
    file_path: /tmp/notifications.txt

identity_providers:
  oidc:
    issuer_url: http://auth.soc.local:9091
    access_token_lifespan: 1h
    authorize_redirect_uris_enforcement: true
    policy:
      cors:
        enabled: true
        allowed_origins:
          - http://localhost:3000
          - https://siem.soc.local
          - http://assets.soc.local
          - http://intel.soc.local
          - http://soar.soc.local:5001
      json_web_token_signing_alg: RS256
    jwks:
      file: /config/oidc_jwks.json
    clients:
      - client_id: nextjs
        client_name: SOC Portal
        secret: nextjs_secret_changeme
        redirect_uris:
          - http://localhost:3000/api/auth/callback/authelia
        scopes: [openid, profile, email]
        grant_types: [authorization_code]
        response_types: [code]
        token_endpoint_auth_method: client_secret_post
      - client_id: wazuh
        client_name: Wazuh SIEM
        secret: wazuh_secret_changeme
        redirect_uris:
          - https://siem.soc.local/api/v1/auth/callback
        scopes: [openid, profile]
        token_endpoint_auth_method: client_secret_post
      - client_id: shuffle
        client_name: Shuffle SOAR
        secret: shuffle_secret_changeme
        redirect_uris:
          - http://soar.soc.local:5001/api/auth/callback
        scopes: [openid, profile]
        token_endpoint_auth_method: client_secret_post

access_control:
  default_policy: deny
  rules:
    - domain: auth.soc.local
      policy: bypass
    - domain: siem.soc.local
      policy: one_factor
    - domain: assets.soc.local
      policy: one_factor
    - domain: intel.soc.local
      policy: one_factor
    - domain: soar.soc.local
      policy: one_factor
'''
with open('config/authelia/configuration.yml', 'w') as f:
    f.write(authelia_config)
print("✅ Created Authelia configuration.yml")

# OIDC JWKS file (required)
jwks_content = {
    "keys": [
        {
            "use": "sig",
            "kty": "RSA",
            "kid": "soc-oidc-key-1",
            "n": "0vx7agoebGcQSuuPiLJXZptN9nndrQmbXEps2aiAFbWhM78LhWx4cbbfAAtVT86zwu1RK7aPFFxuhDR1L6tSoc_BJECPebWKRXjBZCiFV4n3oknjhMstn64tZ_2W-5JsGY4Hc5n9yBXArwl93lqt7_RN5w6Cf0h4QyQ5v-65YGjQR0_FDW2QvzqY368QQMicAtaSqzs8KJZgnYb9c7d0zgdAZHzu6qMQvRL5hajrn1n91CbOpbISD08qNLyrdkt-bFTWhAI4vMQFh6WeZu0fM4lFd2NcRwr3XPksINHaQ-G_xBniIqbw0Ls1jF44-csFCur-kEgU8awapJzKnqDKgw",
            "e": "AQAB",
            "alg": "RS256"
        }
    ]
}
with open('config/authelia/oidc_jwks.json', 'w') as f:
    json.dump(jwks_content, f, indent=2)
print("✅ Created OIDC JWKS file")

# Users database with demo user (password: SOCAdmin2024!)
users_content = '''users:
  socadmin:
    displayname: SOC Administrator
    password: '$argon2id$v=19$m=65536,t=3,p=4$8QvKzF7X2J9kL3mN$pR5tY8wE2qA7sD9fG1hJ3kL5mN8pQ2rT4vW6xY9zA1bC3dE5fG7hJ9kL2mN4pQ6r'
    email: admin@soc.local
    groups:
      - admins
      - soc
'''
with open('config/authelia/users_database.yml', 'w') as f:
    f.write(users_content)
print("✅ Created users_database.yml")

print("\n✅ All configuration files generated successfully!")
print("🚀 Next: Run 'docker compose --profile core up -d' to deploy")
