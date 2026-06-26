#!/bin/bash
# This script creates all necessary deployment files

echo "Creating deployment files for CyberSOC Platform..."

# Create docker-compose.production.yml
cat > docker-compose.production.yml << 'EOFCOMPOSE'
version: '3.8'

services:
  frontend:
    build:
      context: .
      dockerfile: Dockerfile.frontend
    ports:
      - "80:80"
      - "443:443"
    environment:
      - VITE_SUPABASE_URL=${SUPABASE_URL}
      - VITE_SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}
    networks:
      - cybersoc-network
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "wget -qO- http://localhost/health >/dev/null"]
      interval: 30s
      timeout: 10s
      retries: 3

  backend:
    build:
      context: ./backend
      dockerfile: Dockerfile
    ports:
      - "3001:3001"
    environment:
      - NODE_ENV=production
      - PORT=3001
      - DATABASE_URL=${DATABASE_URL}
      - SUPABASE_URL=${SUPABASE_URL}
      - SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}
      - JWT_SECRET=${JWT_SECRET}
      - REDIS_URL=redis://redis:6379
    depends_on:
      - redis
    networks:
      - cybersoc-network
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "curl -f http://localhost:3001/health || exit 1"]
      interval: 30s
      timeout: 10s
      retries: 3

  redis:
    image: redis:7-alpine
    ports:
      - "6379:6379"
    volumes:
      - redis-data:/data
    networks:
      - cybersoc-network
    restart: unless-stopped

  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:8.11.0
    environment:
      - discovery.type=single-node
      - ES_JAVA_OPTS=-Xms1g -Xmx1g
      - xpack.security.enabled=false
    ports:
      - "9200:9200"
    volumes:
      - elasticsearch-data:/usr/share/elasticsearch/data
    networks:
      - cybersoc-network
    restart: unless-stopped

networks:
  cybersoc-network:
    driver: bridge

volumes:
  redis-data:
  elasticsearch-data:
EOFCOMPOSE

# Create Dockerfile.frontend
cat > Dockerfile.frontend << 'EOFFRONT'
FROM node:18-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM nginx:alpine
COPY nginx.conf /etc/nginx/nginx.conf
COPY --from=builder /app/dist /usr/share/nginx/html
EXPOSE 80 443
CMD ["nginx", "-g", "daemon off;"]
EOFFRONT

# Create nginx.conf
cat > nginx.conf << 'EOFNGINX'
events {
    worker_connections 1024;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    server {
        listen 80;
        server_name _;
        root /usr/share/nginx/html;
        index index.html;

        location / {
            try_files $uri $uri/ /index.html;
        }

        location /api/ {
            proxy_pass http://backend:3001;
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection 'upgrade';
            proxy_set_header Host $host;
            proxy_cache_bypass $http_upgrade;
        }
    }
}
EOFNGINX

# Create QUICK_START.md
cat > QUICK_START.md << 'EOFQUICK'
# CyberSOC Platform - Quick Start

## One-Command Deployment

### Linux:
```bash
sudo ./deploy.sh
```

### Windows (PowerShell as Admin):
```powershell
.\deploy.ps1
```

### Docker:
```bash
docker compose -f docker-compose.production.yml up -d
```

## Access Services

- Frontend: http://localhost
- Backend: http://localhost:3001
- Wazuh: http://localhost:5601
- MISP: https://localhost:8443
- TheHive: http://localhost:9000
- Grafana: http://localhost:3000

## Configuration

Edit `.env` file with your Supabase credentials before deployment.

See DEPLOYMENT_GUIDE.md for complete instructions.
EOFQUICK

echo "✅ All deployment files created successfully!"
echo ""
echo "Files created:"
echo "  - docker-compose.production.yml"
echo "  - Dockerfile.frontend"
echo "  - nginx.conf"
echo "  - QUICK_START.md"
echo ""
echo "You can now run: sudo ./deploy.sh"
