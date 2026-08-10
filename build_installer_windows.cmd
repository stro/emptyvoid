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

if not exist build mkdir build
cd build

REM Configure with CMake (only if CMakeLists.txt changed or build dir is new)
if "%FRESH_BUILD%"=="true" goto configure
if not exist CMakeCache.txt goto configure
echo Skipping CMake configuration (cache exists)
goto build

:configure
echo Configuring project...
cmake .. -G "Visual Studio 17 2022" -A x64
if errorlevel 1 exit /b %errorlevel%

:build
if "%FRESH_BUILD%"=="true" goto clean_build
goto normal_build

:clean_build
echo Building project with clean first (--fresh)...
cmake --build . --config Release --clean-first
if errorlevel 1 exit /b %errorlevel%
goto done

:normal_build
echo Building project incrementally...
cmake --build . --config Release
if errorlevel 1 exit /b %errorlevel%

:done
echo Build completed successfully.
