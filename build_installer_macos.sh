#!/bin/bash

# Build and package Empty Void plugin installer for macOS

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check for --fresh flag
FRESH_BUILD=false
if [ "$1" = "--fresh" ]; then
    FRESH_BUILD=true
fi

echo -e "${GREEN}Building Empty Void macOS Installer${NC}"

# Get script directory
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR"

# Single source of truth for the version: project() in CMakeLists.txt
VERSION=$(sed -nE 's/^project\(EmptyVoid VERSION ([0-9.]+)\).*/\1/p' CMakeLists.txt)
if [ -z "$VERSION" ]; then
    echo -e "${RED}Could not read version from CMakeLists.txt${NC}"
    exit 1
fi

# Initialize JUCE submodule if not already initialized
if [ ! -f "JUCE/CMakeLists.txt" ]; then
    echo -e "${YELLOW}Initializing JUCE submodule...${NC}"
    if ! git submodule update --init --recursive; then
        echo -e "${RED}Failed to initialize JUCE submodule${NC}"
        exit 1
    fi
fi

# Clean build directory if --fresh flag is set
if [ "$FRESH_BUILD" = true ]; then
    echo -e "${YELLOW}Cleaning build directory (--fresh)...${NC}"
    rm -rf build
    mkdir -p build
else
    echo -e "${YELLOW}Using existing build directory (use --fresh for clean build)${NC}"
    mkdir -p build
fi
cd build

# Configure with CMake (only if CMakeLists.txt changed or build dir is new)
if [ "$FRESH_BUILD" = true ] || [ ! -f CMakeCache.txt ]; then
    echo -e "${YELLOW}Configuring project...${NC}"
    cmake .. -G Xcode -DCMAKE_OSX_DEPLOYMENT_TARGET=10.14
else
    echo -e "${YELLOW}Skipping CMake configuration (cache exists)${NC}"
fi

# Build the project
if [ "$FRESH_BUILD" = true ]; then
    echo -e "${YELLOW}Building plugins with clean first...${NC}"
    cmake --build . --config Release --clean-first
else
    echo -e "${YELLOW}Building plugins incrementally...${NC}"
    cmake --build . --config Release
fi

# Create package staging directory
echo -e "${YELLOW}Creating package staging directory...${NC}"
PKG_ROOT="pkg_root"
rm -rf "$PKG_ROOT"
mkdir -p "$PKG_ROOT/Library/Audio/Plug-Ins/Components"
mkdir -p "$PKG_ROOT/Library/Audio/Plug-Ins/VST3"

# Copy built plugins to staging directory
echo -e "${YELLOW}Copying plugins to staging directory...${NC}"
cp -R "EmptyVoid_artefacts/Release/AU/EmptyVoid.component" "$PKG_ROOT/Library/Audio/Plug-Ins/Components/"
cp -R "EmptyVoid_artefacts/Release/VST3/EmptyVoid.vst3" "$PKG_ROOT/Library/Audio/Plug-Ins/VST3/"

# Create component package
echo -e "${YELLOW}Creating component package...${NC}"
pkgbuild \
    --root "$PKG_ROOT" \
    --identifier com.sttek.com.EmptyVoid \
    --version "$VERSION" \
    --install-location / \
    "EmptyVoid-${VERSION}.pkg"

# Create distribution XML
echo -e "${YELLOW}Creating distribution XML...${NC}"
cat > distribution.xml <<EOF
<?xml version="1.0" encoding="utf-8"?>
<installer-script minSpecVersion="1.0">
    <title>Empty Void Plugin Installer</title>
    <welcome file="welcome.html" mime-type="text/html"/>
    <license file="license.txt" mime-type="text/plain"/>
    <conclusion file="conclusion.html" mime-type="text/html"/>
    <options customize="never" allow-external-scripts="no"/>
    <choices-outline>
        <line choice="choice1"/>
    </choices-outline>
    <choice id="choice1" visible="false">
        <pkg-ref id="com.sttek.com.EmptyVoid"/>
    </choice>
    <pkg-ref id="com.sttek.com.EmptyVoid">EmptyVoid-${VERSION}.pkg</pkg-ref>
</installer-script>
EOF

# Create welcome HTML
cat > welcome.html <<EOF
<html>
<head>
<style>
    body { font-family: -apple-system, sans-serif; margin: 20px; }
    h1 { color: #333; }
    p { color: #666; }
</style>
</head>
<body>
    <h1>Empty Void Plugin Installer</h1>
    <p>This installer will place the Empty Void audio plugin in your system plugin directories.</p>
    <p><strong>Components to be installed:</strong></p>
    <ul>
        <li>AU Plugin: /Library/Audio/Plug-Ins/Components/</li>
        <li>VST3 Plugin: /Library/Audio/Plug-Ins/VST3/</li>
    </ul>
    <p>After installation, you may need to rescan plugins in your DAW.</p>
</body>
</html>
EOF

# Create license text
cat > license.txt <<EOF
Creative Commons Attribution-NonCommercial 4.0 International License

Copyright (c) 2026 sttek.com

You are free to:
- Share: copy and redistribute the material in any medium or format
- Adapt: remix, transform, and build upon the material

Under the following terms:
- Attribution: You must give appropriate credit, provide a link to the license, and indicate if changes were made.
- NonCommercial: You may not use the material for commercial purposes.

No additional restrictions — You may not apply legal terms or technological measures that legally restrict others from doing anything the license permits.

To view a copy of this license, visit:
https://creativecommons.org/licenses/by-nc/4.0/
EOF

# Create conclusion HTML
cat > conclusion.html <<EOF
<html>
<head>
<style>
    body { font-family: -apple-system, sans-serif; margin: 20px; }
    h1 { color: #333; }
    p { color: #666; }
</style>
</head>
<body>
    <h1>Installation Complete</h1>
    <p>Empty Void has been successfully installed.</p>
    <p><strong>Next steps:</strong></p>
    <ul>
        <li>Restart your DAW application</li>
        <li>Rescan for new plugins if needed</li>
        <li>Look for "Empty Void" in your plugin list</li>
    </ul>
    <p>For support, visit: sttek.com</p>
</body>
</html>
EOF

# Create distribution package
echo -e "${YELLOW}Creating distribution package...${NC}"
productbuild \
    --distribution distribution.xml \
    --package-path . \
    --resources . \
    "Release/EmptyVoid-Installer-${VERSION}.pkg"

# Verify the package contains both plugin binaries where hosts look for them
echo -e "${YELLOW}Verifying package contents...${NC}"
PAYLOAD=$(pkgutil --payload-files "EmptyVoid-${VERSION}.pkg")
for EXPECTED in \
    "./Library/Audio/Plug-Ins/Components/EmptyVoid.component/Contents/MacOS/EmptyVoid" \
    "./Library/Audio/Plug-Ins/VST3/EmptyVoid.vst3/Contents/MacOS/EmptyVoid"; do
    if ! grep -qxF "$EXPECTED" <<< "$PAYLOAD"; then
        echo -e "${RED}Package is missing ${EXPECTED}${NC}"
        exit 1
    fi
done

# Clean up temporary files
echo -e "${YELLOW}Cleaning up temporary files...${NC}"
rm -rf "$PKG_ROOT"
rm -f distribution.xml welcome.html license.txt conclusion.html "EmptyVoid-${VERSION}.pkg"

echo -e "${GREEN}Installer created successfully: build/Release/EmptyVoid-Installer-${VERSION}.pkg${NC}"
ls -lh "Release/EmptyVoid-Installer-${VERSION}.pkg"
