@echo off
setlocal

set "SCRIPT_DIR=%~dp0"
cd /d "%SCRIPT_DIR%"

echo Building Empty Void Windows installer...

REM Initialize JUCE submodule if not already initialized
if not exist "JUCE\CMakeLists.txt" (
    echo Initializing JUCE submodule...
    git submodule update --init --recursive
    if errorlevel 1 (
        echo Failed to initialize JUCE submodule
        exit /b 1
    )
)

REM Check for --fresh flag
set FRESH_BUILD=false
if "%~1"=="--fresh" set FRESH_BUILD=true

REM --fresh wipes build\ (same as build_installer_macos.sh), so stale bundles and caches go too
if "%FRESH_BUILD%"=="true" (
    if exist build (
        echo Removing build directory ^(--fresh^)...
        rmdir /s /q build
        if exist build (
            echo Failed to remove build directory. Close any program using files in it and retry.
            exit /b 1
        )
    )
)

if not exist build mkdir build
cd build

REM Configure with CMake (only if CMakeLists.txt changed or build dir is new)
if not exist CMakeCache.txt goto configure
echo Skipping CMake configuration (cache exists)
goto build

:configure
echo Configuring project...
cmake .. -G "Visual Studio 17 2022" -A x64
if errorlevel 1 exit /b %errorlevel%

:build
echo Building project...
cmake --build . --config Release
if errorlevel 1 exit /b %errorlevel%

:done
echo Build completed successfully.
echo Installers: %CD%\Release
