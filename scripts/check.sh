#!/bin/bash
# Lint + build + test. Usage: scripts/check.sh [--fix]
#   --fix   apply clang-format instead of only checking
# clang-format and shellcheck are optional: their checks are skipped (with a note) when missing.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

FIX=false
[ "${1:-}" = "--fix" ] && FIX=true

FAILED=0
step() { echo; echo "==> $*"; }

CXX_FILES=(Source/*.cpp Source/*.h Tests/*.cpp)
SH_FILES=(build_installer_macos.sh scripts/*.sh)

step "clang-format"
if command -v clang-format >/dev/null; then
    if $FIX; then
        clang-format -i "${CXX_FILES[@]}"
    elif ! clang-format --dry-run --Werror "${CXX_FILES[@]}"; then
        echo "Formatting issues found: run scripts/check.sh --fix"
        FAILED=1
    fi
else
    echo "skipped: clang-format not installed (brew install clang-format)"
fi

step "shellcheck"
if command -v shellcheck >/dev/null; then
    shellcheck "${SH_FILES[@]}" || FAILED=1
else
    echo "skipped: shellcheck not installed (brew install shellcheck)"
fi

step "build (warnings as errors)"
# shellcheck source=scripts/find-cmake.sh
source "$ROOT/scripts/find-cmake.sh"
if ! find_cmake; then
    echo "CMake not found: install it (cmake.org or Homebrew), put it on PATH, or set CMAKE=/path/to/cmake"
    exit 1
fi
# The copy into ~/Library/Audio/Plug-Ins is on here so the auval test validates this build
mkdir -p build
if [ -f build/CMakeCache.txt ]; then
    cmake -S . -B build -DEMPTYVOID_WERROR=ON -DEMPTYVOID_BUILD_TESTS=ON -DEMPTYVOID_COPY_PLUGIN_AFTER_BUILD=ON >/dev/null
else
    cmake -S . -B build -G Xcode -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0 -DEMPTYVOID_WERROR=ON -DEMPTYVOID_BUILD_TESTS=ON -DEMPTYVOID_COPY_PLUGIN_AFTER_BUILD=ON >/dev/null
fi
cmake --build build --config Release -- -quiet || FAILED=1

step "tests"
ctest --test-dir build -C Release --output-on-failure || FAILED=1

echo
if [ "$FAILED" -ne 0 ]; then
    echo "CHECKS FAILED"
    exit 1
fi
echo "All checks passed"
