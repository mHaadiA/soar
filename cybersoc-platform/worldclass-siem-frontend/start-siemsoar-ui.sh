#!/bin/bash

echo "🚀 Starting SIEMSoar World-Class UI"
echo "=================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if node is installed
if ! command -v node &> /dev/null; then
    echo -e "${RED}❌ Node.js is not installed${NC}"
    echo "Please install Node.js 18+ first"
    exit 1
fi

echo -e "${GREEN}✅ Node.js version: $(node --version)${NC}"

# Check if we're in the right directory
if [ ! -f "package.json" ]; then
    echo -e "${RED}❌ Not in the correct directory${NC}"
    echo "Please run this script from ~/cybersoc-platform/worldclass-siem-frontend"
    exit 1
fi

# Kill any existing vite processes
echo -e "${YELLOW}📡 Cleaning up existing processes...${NC}"
pkill -f "vite" 2>/dev/null
sleep 2

# Check if node_modules exists
if [ ! -d "node_modules" ]; then
    echo -e "${YELLOW}📦 Installing dependencies...${NC}"
    npm install
fi

# Check if port 3002 is in use
if lsof -Pi :3002 -sTCP:LISTEN -t >/dev/null 2>&1; then
    echo -e "${YELLOW}⚠️  Port 3002 is in use, trying port 3003...${NC}"
    PORT=3003
else
    PORT=3002
fi

# Start the server
echo -e "${GREEN}🎯 Starting server on port $PORT...${NC}"
echo ""
echo -e "${GREEN}✅ SIEMSoar UI is starting!${NC}"
echo ""
echo "Access your SIEMSoar platform at:"
echo -e "  ${GREEN}► http://localhost:$PORT${NC}"
echo -e "  ${GREEN}► http://10.50.35.186:$PORT${NC}"
echo ""
echo "Available pages:"
echo "  📊 Dashboard:      http://10.50.35.186:$PORT/"
echo "  🚨 Alerts:         http://10.50.35.186:$PORT/alerts"
echo "  📋 Cases:          http://10.50.35.186:$PORT/cases"
echo "  📄 Compliance:     http://10.50.35.186:$PORT/compliance"
echo "  🧠 Threat Intel:    http://10.50.35.186:$PORT/threat-intel"
echo "  💻 Agents:         http://10.50.35.186:$PORT/agents"
echo "  ⚡ Real-time:      http://10.50.35.186:$PORT/realtime"
echo ""
echo -e "${YELLOW}Press Ctrl+C to stop the server${NC}"
echo "=========================================="
echo ""

# Start the dev server
npm run dev -- --host 0.0.0.0 --port $PORT
