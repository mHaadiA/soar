#!/bin/bash

###############################################################################
# Complete UI Fix and Serve Script
# Automatically creates all missing components and serves the UI
###############################################################################

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

WORK_DIR="$(pwd)"
SOC_DIR="$WORK_DIR/soc-command-center"
SRC_DIR="$SOC_DIR/src"
PAGES_DIR="$SRC_DIR/pages"
COMPONENTS_DIR="$SRC_DIR/components"
APP_FILE="$SRC_DIR/App.jsx"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Complete UI Fix & Serve Script${NC}"
echo -e "${BLUE}========================================${NC}"

# Function to create a placeholder page
create_page() {
    local page_name=$1
    local file_path="$PAGES_DIR/${page_name}.jsx"
    
    if [ ! -f "$file_path" ]; then
        echo -e "${YELLOW}Creating missing page: ${page_name}.jsx${NC}"
        cat > "$file_path" << EOF
import React from 'react';

const ${page_name} = () => {
  return (
    <div className="p-6">
      <h1 className="text-2xl font-bold mb-4">${page_name}</h1>
      <div className="bg-blue-50 border-l-4 border-blue-400 p-4">
        <p className="text-blue-700">
          ${page_name} module loaded successfully.
        </p>
        <p className="text-blue-600 mt-2 text-sm">
          This is a placeholder component. Customize as needed.
        </p>
      </div>
    </div>
  );
};

export default ${page_name};
EOF
        echo -e "${GREEN}✓ Created ${page_name}.jsx${NC}"
    else
        echo -e "${GREEN}✓ ${page_name}.jsx already exists${NC}"
    fi
}

# Ensure directories exist
mkdir -p "$PAGES_DIR"
mkdir -p "$COMPONENTS_DIR"

# Extract all page imports from App.jsx
echo -e "${YELLOW}Scanning App.jsx for missing components...${NC}"

if [ ! -f "$APP_FILE" ]; then
    echo -e "${RED}Error: App.jsx not found at $APP_FILE${NC}"
    exit 1
fi

# Common pages that might be imported
COMMON_PAGES=("Dashboard" "Incidents" "Alerts" "Assets" "Settings" "Reports" "Users" "Analytics" "Threats" "Compliance")

# Create all common pages
for page in "${COMMON_PAGES[@]}"; do
    create_page "$page"
done

# Also check for any other imports dynamically
while IFS= read -r line; do
    if [[ $line =~ import.*from.*[\"\']\.\/pages\/([A-Za-z]+)[\"\'] ]]; then
        page_name="${BASH_REMATCH[1]}"
        create_page "$page_name"
    fi
done < "$APP_FILE"

# Navigate to SOC Command Center
cd "$SOC_DIR"

echo -e "${YELLOW}Installing dependencies...${NC}"
npm install --legacy-peer-deps --silent

echo -e "${YELLOW}Building production bundle...${NC}"
if npm run build; then
    echo -e "${GREEN}✓ Build successful!${NC}"
else
    echo -e "${RED}✗ Build failed. Check errors above.${NC}"
    exit 1
fi

# Copy to root dist folder
if [ -d "dist" ]; then
    cd "$WORK_DIR"
    rm -rf dist
    cp -r "$SOC_DIR/dist" "$WORK_DIR/dist"
    echo -e "${GREEN}✓ Build artifacts copied to $WORK_DIR/dist${NC}"
    
    # Check if serve is available
    if ! command -v serve &> /dev/null; then
        echo -e "${YELLOW}Installing serve package...${NC}"
        npm install -g serve --silent
    fi
    
    echo -e "${BLUE}========================================${NC}"
    echo -e "${GREEN}  UI is ready to serve!${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""
    echo -e "${YELLOW}Starting local server on port 3000...${NC}"
    echo -e "${BLUE}Access your UI at: http://localhost:3000${NC}"
    echo -e "${BLUE}Or from other machines: http://$(hostname -I | awk '{print $1}'):3000${NC}"
    echo ""
    echo -e "${YELLOW}Press Ctrl+C to stop the server${NC}"
    echo ""
    
    # Start the server
    cd dist
    serve -l 3000
else
    echo -e "${RED}✗ No dist folder created. Build may have failed silently.${NC}"
    exit 1
fi
