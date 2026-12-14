@echo off
REM Build with warnings as errors and run tests. Usage: scripts\check.cmd
REM clang-format is optional: the format check is skipped when it is neither on PATH nor in %ProgramFiles%\LLVM\bin.
setlocal
cd /d "%~dp0.."
set FAILED=0

echo =^> clang-format
REM On PATH, or in the LLVM installer's default folder (it doesn't add itself to PATH by default)
set "CLANG_FORMAT="
for /f "delims=" %%i in ('where clang-format 2^>nul') do if not defined CLANG_FORMAT set "CLANG_FORMAT=%%i"
if not defined CLANG_FORMAT if exist "%ProgramFiles%\LLVM\bin\clang-format.exe" set "CLANG_FORMAT=%ProgramFiles%\LLVM\bin\clang-format.exe"
if not defined CLANG_FORMAT (
    echo skipped: clang-format not found ^(not on PATH, not in %%ProgramFiles%%\LLVM\bin^)
) else (
    "%CLANG_FORMAT%" --dry-run --Werror Source\PluginProcessor.cpp Source\PluginProcessor.h Source\PluginEditor.cpp Source\PluginEditor.h Tests\EmptyVoidTests.cpp
    if errorlevel 1 set FAILED=1
)

echo =^> build (warnings as errors)
if not exist build\CMakeCache.txt (
    cmake -S . -B build -G "Visual Studio 17 2022" -A x64 -DEMPTYVOID_WERROR=ON -DEMPTYVOID_BUILD_TESTS=ON
) else (
    cmake -S . -B build -DEMPTYVOID_WERROR=ON -DEMPTYVOID_BUILD_TESTS=ON
)
if errorlevel 1 exit /b 1
cmake --build build --config Release
if errorlevel 1 set FAILED=1

echo =^> tests
ctest --test-dir build -C Release --output-on-failure
if errorlevel 1 set FAILED=1

if "%FAILED%"=="1" (
    echo CHECKS FAILED
    exit /b 1
)
echo All checks passed
