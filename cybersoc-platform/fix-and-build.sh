#!/bin/bash

###############################################################################
# Auto-Fix Missing Components and Build Script
# 
# Scans App.jsx for missing page imports and creates placeholder components
# for each one, then builds the SOC Command Center UI.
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

echo -e "${GREEN}Starting Auto-Fix and Build Process...${NC}"

# Ensure pages directory exists
mkdir -p "$PAGES_DIR"

# Function to create a placeholder component
create_placeholder() {
    local component_name=$1
    local file_path="$PAGES_DIR/${component_name}.jsx"
    
    if [ ! -f "$file_path" ]; then
        echo -e "${YELLOW}Creating missing component: ${component_name}.jsx${NC}"
        cat > "$file_path" << EOF
import React from 'react';

const ${component_name} = () => {
  return (
    <div className="p-6">
      <h1 className="text-2xl font-bold mb-4">${component_name} Dashboard</h1>
      <div className="bg-blue-50 border-l-4 border-blue-400 p-4">
        <p className="text-blue-700">
          Placeholder for the ${component_name} module.
          Implementation pending.
        </p>
      </div>
    </div>
  );
};

export default ${component_name};
EOF
        echo -e "${GREEN}Created: $file_path${NC}"
    else
        echo -e "${BLUE}Exists: ${component_name}.jsx${NC}"
    fi
}

# Extract imported pages from App.jsx if it exists
if [ -f "$APP_FILE" ]; then
    echo -e "${BLUE}Scanning App.jsx for missing page components...${NC}"
    
    # Look for imports like: import ... from "./pages/ComponentName"
    # or direct usage patterns if imports are grouped
    while IFS= read -r line; do
        if [[ $line =~ ./pages/([A-Za-z0-9_]+) ]]; then
            component="${BASH_REMATCH[1]}"
            create_placeholder "$component"
        fi
    done < <(grep -E "from [\"']\.\/pages\/[A-Za-z0-9_]+" "$APP_FILE" 2>/dev/null || true)
    
    # Also check for common SOC components that might be imported dynamically or hardcoded
    common_components=("Dashboard" "Incidents" "Alerts" "Assets" "Vulnerabilities" "Compliance" "Reports" "Settings" "Users" "Threats")
    for comp in "${common_components[@]}"; do
        create_placeholder "$comp"
    done
else
    echo -e "${RED}Warning: App.jsx not found at $APP_FILE${NC}"
fi

# Navigate to SOC Command Center
cd "$SOC_DIR"

if [ ! -f "package.json" ]; then
    echo -e "${RED}Error: package.json not found in $SOC_DIR${NC}"
    exit 1
fi

# Install Dependencies
echo -e "${YELLOW}Installing dependencies...${NC}"
npm install --legacy-peer-deps --silent

# Build the Project
echo -e "${YELLOW}Building SOC Command Center...${NC}"
if npm run build; then
    echo -e "${GREEN}Build successful!${NC}"
else
    echo -e "${RED}Build failed. Check errors above.${NC}"
    # Try to identify specific missing file from error output if needed
    exit 1
fi

# Verify Output
if [ -d "dist" ]; then
    echo -e "${GREEN}Build output located in: $SOC_DIR/dist${NC}"
    
    # Copy to root dist for unified serving
    if [ -d "$WORK_DIR/dist" ]; then
        rm -rf "$WORK_DIR/dist"
    fi
    cp -r "$SOC_DIR/dist" "$WORK_DIR/dist"
    echo -e "${GREEN}Copied build artifacts to $WORK_DIR/dist${NC}"
    
    echo ""
    echo "=========================================="
    echo -e "${GREEN}SUCCESS! UI is ready.${NC}"
    echo "To test locally: cd $WORK_DIR/dist && npx serve"
    echo "Or configure Nginx to serve: $WORK_DIR/dist"
    echo "=========================================="
else
    echo -e "${RED}Build failed: No 'dist' directory found.${NC}"
    exit 1
fi
