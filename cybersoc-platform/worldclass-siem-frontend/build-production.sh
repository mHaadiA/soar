#!/bin/bash

echo "🏗️  Building SIEMSoar UI for Production"
echo "======================================"
echo ""

# Install dependencies if needed
if [ ! -d "node_modules" ]; then
    echo "📦 Installing dependencies..."
    npm install
fi

# Create production environment file
cat > .env.production << 'ENVEOF'
VITE_WAZUH_API_URL=http://10.50.35.186:55000
VITE_WAZUH_USER=admin
VITE_WAZUH_PASSWORD=admin
VITE_THEHIVE_API_URL=http://10.50.35.186:9000
VITE_THEHIVE_API_KEY=demo-key
VITE_SIEMSOAR_API_URL=http://10.50.35.186:3101
VITE_WS_URL=ws://10.50.35.186:3101
ENVEOF

echo "🔨 Building the application..."
npm run build

if [ -d "dist" ]; then
    echo -e "\033[0;32m✅ Build successful!\033[0m"
    echo ""
    echo "Build size:"
    du -sh dist/
    echo ""
    echo "To serve the production build:"
    echo "  npx serve -s dist -p 3002"
    echo ""
    echo "Or with Docker:"
    echo "  docker build -t siemsoar-ui ."
    echo "  docker run -d -p 3002:80 siemsoar-ui"
else
    echo -e "\033[0;31m❌ Build failed\033[0m"
    exit 1
fi
