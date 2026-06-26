#!/bin/bash

###############################################################################
# Ultimate Fix, Build & Serve Script
# Automatically resolves missing components, builds, and serves the UI.
###############################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

WORK_DIR="$(pwd)"
SOC_DIR="$WORK_DIR/soc-command-center"
SRC_DIR="$SOC_DIR/src"
PAGES_DIR="$SRC_DIR/pages"
APP_FILE="$SRC_DIR/App.jsx"

echo -e "${BLUE}=========================================${NC}"
echo -e "${BLUE}  Starting World-Class UI Repair & Serve ${NC}"
echo -e "${BLUE}=========================================${NC}"

if [ ! -d "$SOC_DIR" ]; then
    echo -e "${RED}Error: soc-command-center directory not found.${NC}"
    exit 1
fi

cd "$SOC_DIR"

# 1. Install Visual Dependencies
echo -e "${YELLOW}Installing visual libraries (Recharts, Lucide, etc.)...${NC}"
npm install recharts lucide-react clsx tailwind-merge --legacy-peer-deps > /dev/null 2>&1
echo -e "${GREEN}Dependencies installed.${NC}"

# 2. Identify Missing Pages from App.jsx
echo -e "${YELLOW}Scanning App.jsx for missing components...${NC}"

if [ ! -f "$APP_FILE" ]; then
    echo -e "${RED}Error: App.jsx not found.${NC}"
    exit 1
fi

# Extract imported page names (e.g., import Dashboard from './pages/Dashboard')
MISSING_PAGES=()
while IFS= read -r line; do
    if [[ $line =~ import.*from.*\'\.\/pages\/([A-Za-z]+)\' ]]; then
        PAGE_NAME="${BASH_REMATCH[1]}"
        FILE_PATH="$PAGES_DIR/${PAGE_NAME}.jsx"
        if [ ! -f "$FILE_PATH" ]; then
            MISSING_PAGES+=("$PAGE_NAME")
        fi
    fi
done < "$APP_FILE"

# 3. Generate Missing Pages
if [ ${#MISSING_PAGES[@]} -eq 0 ]; then
    echo -e "${GREEN}All required page files exist.${NC}"
else
    echo -e "${YELLOW}Found ${#MISSING_PAGES[@]} missing pages. Generating placeholders...${NC}"
    mkdir -p "$PAGES_DIR"
    
    for PAGE in "${MISSING_PAGES[@]}"; do
        FILE_PATH="$PAGES_DIR/${PAGE}.jsx"
        echo -e "  Creating ${PAGE}.jsx..."
        
        # Generate a professional placeholder based on page name
        cat > "$FILE_PATH" << EOF
import React from 'react';
import { AlertCircle, CheckCircle, Activity } from 'lucide-react';

const ${PAGE} = () => {
  return (
    <div className="space-y-6 animate-in fade-in duration-500">
      <div className="flex items-center justify-between">
        <h1 className="text-3xl font-bold text-slate-100">${PAGE} Management</h1>
        <div className="flex space-x-2">
          <button className="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm font-medium transition-colors">
            Refresh Data
          </button>
          <button className="px-4 py-2 bg-slate-700 hover:bg-slate-600 text-white rounded-lg text-sm font-medium transition-colors">
            Export
          </button>
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        <div className="bg-slate-800/50 border border-slate-700 p-6 rounded-xl backdrop-blur-sm">
          <div className="flex items-center space-x-4">
            <div className="p-3 bg-blue-500/10 rounded-lg">
              <Activity className="w-6 h-6 text-blue-400" />
            </div>
            <div>
              <p className="text-sm text-slate-400">Total ${PAGE}</p>
              <p className="text-2xl font-bold text-white">0</p>
            </div>
          </div>
        </div>
        <div className="bg-slate-800/50 border border-slate-700 p-6 rounded-xl backdrop-blur-sm">
          <div className="flex items-center space-x-4">
            <div className="p-3 bg-green-500/10 rounded-lg">
              <CheckCircle className="w-6 h-6 text-green-400" />
            </div>
            <div>
              <p className="text-sm text-slate-400">Resolved</p>
              <p className="text-2xl font-bold text-white">0</p>
            </div>
          </div>
        </div>
        <div className="bg-slate-800/50 border border-slate-700 p-6 rounded-xl backdrop-blur-sm">
          <div className="flex items-center space-x-4">
            <div className="p-3 bg-red-500/10 rounded-lg">
              <AlertCircle className="w-6 h-6 text-red-400" />
            </div>
            <div>
              <p className="text-sm text-slate-400">Critical</p>
              <p className="text-2xl font-bold text-white">0</p>
            </div>
          </div>
        </div>
      </div>

      <div className="bg-slate-800/50 border border-slate-700 rounded-xl p-8 text-center backdrop-blur-sm">
        <div className="inline-flex p-4 bg-slate-700/50 rounded-full mb-4">
          <Activity className="w-8 h-8 text-slate-400" />
        </div>
        <h3 className="text-xl font-semibold text-white mb-2">${PAGE} Module Ready</h3>
        <p className="text-slate-400 max-w-md mx-auto">
          The ${PAGE} interface is initialized. Connect to the Wazuh API in the configuration to populate real-time data.
        </p>
      </div>
    </div>
  );
};

export default ${PAGE};
EOF
    done
    echo -e "${GREEN}Placeholders generated successfully.${NC}"
fi

# 4. Build the Project
echo -e "${YELLOW}Building production bundle...${NC}"
npm run build

if [ -d "dist" ]; then
    echo -e "${GREEN}Build successful!${NC}"
    
    # 5. Serve the UI
    echo -e "${YELLOW}Starting local server on port 8080...${NC}"
    
    # Check if 'serve' is installed globally, if not use npx
    if ! command -v serve &> /dev/null; then
        npx serve dist -l 8080 &
    else
        serve dist -l 8080 &
    fi
    
    SERVER_PID=$!
    sleep 2
    
    echo ""
    echo -e "${BLUE}=========================================${NC}"
    echo -e "${GREEN}SUCCESS! UI is now running.${NC}"
    echo -e "${BLUE}=========================================${NC}"
    echo -e "Access the UI at: ${GREEN}http://localhost:8080${NC}"
    echo -e "Or via IP: ${GREEN}http://$(hostname -I | awk '{print $1}'):8080${NC}"
    echo -e "${YELLOW}Press Ctrl+C to stop the server.${NC}"
    echo -e "${BLUE}=========================================${NC}"
    
    # Keep the script running to maintain the server
    wait $SERVER_PID
else
    echo -e "${RED}Build failed. Check logs above.${NC}"
    exit 1
fi
