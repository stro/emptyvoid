#!/bin/bash

# Build and package Empty Void plugin installer for macOS

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Two installers, both universal (arm64 and x86_64):
#   default   macOS 12.0+, builds with current Xcode (Xcode 27 supports deployment targets 12.0 and up)
#   --legacy  macOS 10.14+, needs an Xcode that still supports 10.14 (12.2 to 16.x), for older Macs
FRESH_BUILD=false
LEGACY=false
for ARG in "$@"; do
    case "$ARG" in
        --fresh) FRESH_BUILD=true ;;
        --legacy) LEGACY=true ;;
        *)
            echo -e "${RED}Unknown option: ${ARG} (use --fresh, --legacy)${NC}"
            exit 1
            ;;
    esac
done

if [ "$LEGACY" = true ]; then
    MIN_MACOS=10.14
    BUILD_DIR=build-legacy
    INSTALLER_NAME_SUFFIX="-macOS10.14"
else
    MIN_MACOS=12.0
    BUILD_DIR=build
    INSTALLER_NAME_SUFFIX=""
fi

echo -e "${GREEN}Building Empty Void macOS Installer (macOS ${MIN_MACOS} and later)${NC}"

# Get script directory
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR"

# Single source of truth for the version: project() in CMakeLists.txt
VERSION=$(sed -nE 's/^project\(EmptyVoid VERSION ([0-9.]+)\).*/\1/p' CMakeLists.txt)
if [ -z "$VERSION" ]; then
    echo -e "${RED}Could not read version from CMakeLists.txt${NC}"
    exit 1
fi
INSTALLER_FILE="EmptyVoid-Installer-${VERSION}${INSTALLER_NAME_SUFFIX}.pkg"

# shellcheck source=scripts/find-cmake.sh
source "$SCRIPT_DIR/scripts/find-cmake.sh"
if ! find_cmake; then
    echo -e "${RED}CMake not found. Install it (cmake.org or Homebrew), put it on PATH, or set CMAKE=/path/to/cmake${NC}"
    exit 1
fi
echo -e "${YELLOW}Using $(command -v cmake) ($(cmake --version | head -1))${NC}"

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
    rm -rf "$BUILD_DIR"
    mkdir -p "$BUILD_DIR"
else
    echo -e "${YELLOW}Using existing build directory (use --fresh for clean build)${NC}"
    mkdir -p "$BUILD_DIR"
fi
cd "$BUILD_DIR"

# Configure with CMake (only if CMakeLists.txt changed or build dir is new)
if [ "$FRESH_BUILD" = true ] || [ ! -f CMakeCache.txt ]; then
    echo -e "${YELLOW}Configuring project...${NC}"
    # Universal binary: without CMAKE_OSX_ARCHITECTURES the Xcode generator builds only the
    # build machine's architecture, and native hosts on the other one can't load the plugin.
    if ! cmake .. -G Xcode "-DCMAKE_OSX_DEPLOYMENT_TARGET=${MIN_MACOS}" "-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64"; then
        # A failed configure leaves a cache behind; remove it so the next run configures again
        rm -f CMakeCache.txt
        echo -e "${RED}Configure failed. If CMake found no compiler, this Xcode ($(xcodebuild -version | head -1)) may not support macOS ${MIN_MACOS}: see CMakeFiles/CMakeConfigureLog.yaml${NC}"
        exit 1
    fi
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
    <!-- Without arm64 in hostArchitectures, Installer on Apple Silicon asks for Rosetta -->
    <options customize="never" allow-external-scripts="no" hostArchitectures="arm64,x86_64"/>
    <!-- Refuse older macOS with a clear message instead of installing plugins that can't load -->
    <allowed-os-versions>
        <os-version min="${MIN_MACOS}"/>
    </allowed-os-versions>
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
    <p>For macOS ${MIN_MACOS} and later, on Apple Silicon and Intel Macs.</p>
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
    "Release/${INSTALLER_FILE}"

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

# Verify both plugin binaries are universal (Apple Silicon and Intel)
for BINARY in \
    "$PKG_ROOT/Library/Audio/Plug-Ins/Components/EmptyVoid.component/Contents/MacOS/EmptyVoid" \
    "$PKG_ROOT/Library/Audio/Plug-Ins/VST3/EmptyVoid.vst3/Contents/MacOS/EmptyVoid"; do
    for ARCH in arm64 x86_64; do
        if ! lipo "$BINARY" -verify_arch "$ARCH"; then
            echo -e "${RED}${BINARY} has no ${ARCH} code (architectures: $(lipo -archs "$BINARY")); rebuild with --fresh${NC}"
            exit 1
        fi
    done
done

# Clean up temporary files
echo -e "${YELLOW}Cleaning up temporary files...${NC}"
rm -rf "$PKG_ROOT"
rm -f distribution.xml welcome.html license.txt conclusion.html "EmptyVoid-${VERSION}.pkg"

echo -e "${GREEN}Installer created successfully: ${BUILD_DIR}/Release/${INSTALLER_FILE} (macOS ${MIN_MACOS} and later)${NC}"
ls -lh "Release/${INSTALLER_FILE}"
