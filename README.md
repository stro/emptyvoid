# Empty Void VST3/AU Plugin

Empty Void is a no-op audio plugin that acts as a MIDI sink. It accepts MIDI input but produces absolutely no audio output. It is designed for music production workflows where you want to route MIDI to a placeholder that prevents the notes from being played by other plugins or interfaces.

## Why?

I have some MIDI tracks in Cakewalk, they are only there to generate tabs for reference during recording. For some reason, unbeknownst to me, Cakewalk still sends something to MIDI OUT during initialization even if tracks are muted. Those MIDI commands ended up in my Fractal device, switching presets and causing all sorts of havok. So I needed a bogus synth where all these commands are going to be sent instead.

So it consumes all MIDI going to it and does absolutely nothing, which is exactly what I need.  

## Building

The code is open-source, so you can compile and install it on your own.

### Prerequisites

1. **JUCE Framework**: Initialize the submodule
   ```bash
   git submodule update --init --recursive
   ```

2. **CMake**: Version 3.22 or higher. Download from https://cmake.org/download/, or on macOS `brew install cmake`. On macOS, `build_installer_macos.sh` and `scripts/check.sh` also find CMake when it isn't on PATH: in `/Applications/CMake.app`, in Homebrew (`/opt/homebrew/bin`, `/usr/local/bin`), in Perl's Alien::cmake3 under `~/perl5`, or wherever `CMAKE=/path/to/cmake` points.

3. **Platform-specific requirements**:
   - **Windows**: Visual Studio 2022 or later
   - **macOS**: Xcode Command Line Tools

4. (Windows only) **WiX**: Version 7.0 or higher. Download from https://github.com/wixtoolset/wix/releases/

5. (Windows only) **Inno Setup**: Version 6.0 or higher. Download from https://jrsoftware.org/isdl.php

6. (Windows only) **UI WiX Extension** (required, for the MSI installer)
   ```bash
   wix extension add WixToolset.UI.wixext
   ```

### Build Instructions

#### Windows

##### All-in-one script (recommended)
This script builds the plugin and creates installers:
```bash
.\build_installer_windows.cmd
```

The build process creates two Windows installers in `build/Release`:
- `EmptyVoid-Installer-x.x.x.exe` - Asks whether to install for all users (the default) or for the current user only
- `EmptyVoid-Installer-x.x.x.msi` - Installs for the current user only

Use one or the other: each installer refuses to run while the other one is installed, and the `.exe` refuses to install in one scope while Empty Void is installed in the other.

Use `--fresh` to delete the `build` directory and build from scratch.

##### Manual local build
```bash
mkdir build
cd build
cmake .. -G "Visual Studio 17 2022" -A x64
cmake --build . --config Release
```
The built plugin will be in `build/EmptyVoid_artefacts/Release/VST3/EmptyVoid.vst3`

#### macOS

##### All-in-one script (recommended)
This script builds the plugin (universal: Apple Silicon and Intel) and creates an installer:
```bash
./build_installer_macos.sh            # macOS 12.0 and later: build/Release/EmptyVoid-Installer-x.x.x.pkg
./build_installer_macos.sh --legacy   # macOS 10.14 and later: build-legacy/Release/EmptyVoid-Installer-x.x.x-macOS10.14.pkg
```
`--legacy` needs an Xcode that still supports macOS 10.14 (12.2 to 16.x); current Xcode supports 12.0 and later only. Add `--fresh` for a clean build.

##### Manual local build
```bash
mkdir build
cd build
cmake .. -G Xcode
cmake --build . --config Release
```

The build doesn't install the plugin: use the installer package. To have each build copy both formats to `~/Library/Audio/Plug-Ins/` for development, configure with `-DEMPTYVOID_COPY_PLUGIN_AFTER_BUILD=ON`.

If you want a clean build, run the command above with --fresh parameter.

### Checks and tests

```bash
scripts/check.sh          # macOS: clang-format, shellcheck, build with warnings as errors, ctest
scripts\check.cmd         # Windows: clang-format, build with warnings as errors, ctest
```

Tests can also be run from the build directory with `ctest -C Release --output-on-failure`. Optional tools: `clang-format`, `shellcheck` (`brew install clang-format shellcheck`) and [pluginval](https://github.com/Tracktion/pluginval). Checks for missing tools are skipped.

### Troubleshooting Build Issues

**Windows:**
- Ensure Visual Studio 2022 is installed with C++ development tools
- Make sure CMake and Inno Setup are in your PATH
- If WiX installation fails, check that the WiX Toolset is properly installed

**macOS:**
- Ensure Xcode Command Line Tools are installed: `xcode-select --install`
- If AU build fails, you may need to sign the plugin for local development
- For AU validation, you may need to run: `auval -v aumu Sp00 Stro`

## Installation

### Windows

Run `EmptyVoid-Installer-x.x.x.exe` and keep the default, "Install for all users": every VST3 host scans `C:\Program Files\Common Files\VST3`.

A per-user install (the `.msi`, the `.exe` with "Install for me only", or a build with `EMPTYVOID_COPY_PLUGIN_AFTER_BUILD=ON`) goes to `%LOCALAPPDATA%\Programs\Common\VST3`. Not every DAW scans that folder: if yours doesn't, add it to the DAW's plugin paths, or install for all users.

The build doesn't install the plugin anywhere. To have each build copy it to `%LOCALAPPDATA%\Programs\Common\VST3` for development, configure with `-DEMPTYVOID_COPY_PLUGIN_AFTER_BUILD=ON`; that copy overwrites a per-user install, and next to an all-users install your DAW sees the plugin twice.

### macOS
Run `EmptyVoid-Installer-x.x.x.pkg` (macOS 12.0 and later), or `EmptyVoid-Installer-x.x.x-macOS10.14.pkg` on macOS 10.14 to 11. Both run natively on Apple Silicon and Intel Macs. They install both formats for all users, to:
- **AU**: `/Library/Audio/Plug-Ins/Components/EmptyVoid.component`
- **VST3**: `/Library/Audio/Plug-Ins/VST3/EmptyVoid.vst3`

The installer isn't signed with an Apple Developer ID, so macOS blocks it the first time you open it. On macOS 15 and later, go to System Settings → Privacy & Security and click Open Anyway; on older versions, right-click the `.pkg` and choose Open.

## License

Creative Commons Attribution-NonCommercial 4.0 International (CC BY-NC 4.0)

You are free to:
- Share - copy and redistribute the material in any medium or format
- Adapt - remix, transform, and build upon the material

Under the following terms:
- Attribution - You must give appropriate credit, provide a link to the license, and indicate if changes were made.
- NonCommercial - You may not use the material for commercial purposes.
