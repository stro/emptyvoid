# shellcheck shell=bash
# Sourced by build_installer_macos.sh and scripts/check.sh: makes sure cmake
# (and ctest next to it) is on PATH. Tries $CMAKE, then PATH, then the usual
# install locations: the CMake.app from cmake.org, Homebrew, and Perl's
# Alien::cmake3 under ~/perl5 (which is never put on PATH by itself).
# Returns 1 if no cmake was found.

find_cmake()
{
    local candidate
    if [ -n "${CMAKE:-}" ] && [ -x "$CMAKE" ]; then
        PATH="$(dirname "$CMAKE"):$PATH"
        return 0
    fi
    command -v cmake >/dev/null 2>&1 && return 0
    for candidate in \
        /Applications/CMake.app/Contents/bin/cmake \
        /opt/homebrew/bin/cmake \
        /usr/local/bin/cmake \
        "$HOME"/perl5/lib/perl5/*/auto/share/dist/Alien-cmake3/bin/cmake; do
        if [ -x "$candidate" ]; then
            PATH="$(dirname "$candidate"):$PATH"
            return 0
        fi
    done
    return 1
}
