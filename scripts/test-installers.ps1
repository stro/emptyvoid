# Installer scenario tests for the Windows installers (per-user, silent).
#
# Installs and uninstalls the .exe and .msi for the current user and checks files, registry, Start menu,
# the "refuse to install over the other installer" checks, same-version MSI upgrades and upgrades from
# the old Inno layout (uninstaller inside the bundle).
#
# Usage, after a Release build (build_installer_windows.cmd):
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\test-installers.ps1 [-TestCopies]
#
# Which installers are tested:
#   - Normally the real ones from build\Release.
#   - When Empty Void is installed for all users, the real installers refuse every per-user install (by
#     design). The script then checks that they do refuse (scenario 0, which changes nothing), and runs
#     scenarios 1-9 on test copies built from the same sources with a different identity (Inno AppId,
#     its uninstall key, MSI UpgradeCode, product name), so they don't see the all-users install, which
#     is left alone. -TestCopies forces this mode.
#
# Needs iscc and wix on PATH. Refuses to start if Empty Void (or a test copy left by an aborted run) is
# installed for the current user. A plugin copied by the build to %LOCALAPPDATA%\Programs\Common\VST3\
# EmptyVoid.vst3 is moved aside for the run and put back afterwards. Logs: build\installer_test\logs.
# Exit code: 0 all checks passed, 1 a check failed, 2 could not run.
param(
    [string]$Repo = (Resolve-Path "$PSScriptRoot\..").Path,
    [switch]$TestCopies
)
$ErrorActionPreference = "Continue"

$version = (Select-String "$Repo\CMakeLists.txt" -Pattern '^project\(EmptyVoid VERSION ([0-9.]+)\)').Matches[0].Groups[1].Value
$rel       = "$Repo\build\Release"
$tmp       = "$Repo\build\installer_test"   # under build\: msiexec runs as a service and can't read some temp folders
$s         = "$tmp\logs"
$realExe   = "$rel\EmptyVoid-Installer-$version.exe"
$realMsi   = "$rel\EmptyVoid-Installer-$version.msi"
$bundleSrc = "$Repo\build\EmptyVoid_artefacts\Release\VST3\EmptyVoid.vst3"
$fragment  = "$Repo\build\installer_obj\Release\vst3_files.wxs"
$vst       = "$env:LOCALAPPDATA\Programs\Common\VST3"
$b         = "$vst\EmptyVoid.vst3"
$compReg   = "HKCU:\Software\sttek.com\EmptyVoid\Components"
$uninstDir = "$env:LOCALAPPDATA\Programs\EmptyVoid"
$uninstRoot = "Software\Microsoft\Windows\CurrentVersion\Uninstall"
$startMenu = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\STTek"
$shortcut  = "$startMenu\Uninstall Empty Void VST3.lnk"

# Real identity: must match the defaults in installer.iss and installer.wxs
$realAppId       = "Empty Void VST3"
$realUpgradeCode = "{1848ABAF-5041-4633-83A5-49AA0F5F9236}"
# Test-copy identity: never shipped
$testAppId       = "Empty Void VST3 Installer Test"
$testUpgradeCode = "{7C3B9E52-1A4F-4D86-B0E7-5F2A8C6D9E14}"

$wi = New-Object -ComObject WindowsInstaller.Installer
$hklm64 = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
$script:fail = 0

function Get-MsiProducts { param($Code = $upgradeCode) @(foreach ($c in $wi.RelatedProducts($Code)) { [string]$c }) }
function Get-UserKey { param($AppId) "HKCU:\$uninstRoot\$AppId`_is1" }
function Invoke-Msi { param($Action, $Pkg, $Name)
    (Start-Process msiexec -ArgumentList @($Action, "`"$Pkg`"", "/qn", "/l*v", "`"$s\it_$Name.log`"") -Wait -PassThru).ExitCode }
function Invoke-Exe { param($File, $Extra, $Name)
    (Start-Process $File -ArgumentList "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART $Extra /LOG=`"$s\it_$Name.log`"" -Wait -PassThru).ExitCode }
function Get-BundleFiles { if (Test-Path $b) { @(Get-ChildItem -Recurse -File $b | ForEach-Object { $_.FullName.Substring($b.Length + 1) } | Sort-Object) } else { @() } }
$expected = @("Contents\Resources\moduleinfo.json", "Contents\x86_64-win\EmptyVoid.vst3")
function Test-BundleExact { (@(Get-BundleFiles) -join "|") -eq ($expected -join "|") }
function Test-LogHas { param($Name, $Pattern) [bool](Select-String "$s\it_$Name.log" -Pattern $Pattern -SimpleMatch -Quiet) }
function Test-Check { param($Name, [bool]$Ok, $Detail = "")
    if ($Ok) { "  PASS  $Name" } else { "  FAIL  $Name  $Detail"; $script:fail++ } }
function Test-CleanState { param($Label)
    Test-Check "$Label`: bundle removed" (-not (Test-Path $b))
    Test-Check "$Label`: no MSI product registered" ((Get-MsiProducts).Count -eq 0)
    Test-Check "$Label`: no Inno uninstall key" (-not (Test-Path $innoKey))
    # only Empty Void's own key: other sttek.com plugins (Metronomicon) have keys next to it
    Test-Check "$Label`: no HKCU component key" (-not (Test-Path "HKCU:\Software\sttek.com\EmptyVoid"))
    Test-Check "$Label`: no uninstaller folder" (-not (Test-Path $uninstDir))
    # the installers remove the per-user VST3 folder when it ends up empty: only other plugins must stay
    Test-Check "$Label`: other per-user plugins kept" (@($otherPlugins | Where-Object { -not (Test-Path "$vst\$_") }).Count -eq 0) }

# --- preconditions (nothing is changed before these pass)
foreach ($f in $realExe, $realMsi, $fragment, $bundleSrc) {
    if (-not (Test-Path $f)) { "Missing $($f): build Release first (build_installer_windows.cmd)"; exit 2 } }
foreach ($id in @(@($realAppId, $realUpgradeCode, "Empty Void"), @($testAppId, $testUpgradeCode, "A test copy of Empty Void (left by an aborted run)"))) {
    if ((Test-Path (Get-UserKey $id[0])) -or (Get-MsiProducts $id[1]).Count -gt 0) {
        "$($id[2]) is installed for the current user by the .exe or the .msi: uninstall it first (Settings > Apps)"; exit 2 } }
# Read the 64-bit view explicitly: the .exe writes there, and a 32-bit PowerShell would otherwise not see it
$machineKey = $hklm64.OpenSubKey("$uninstRoot\$realAppId`_is1")
if ($hklm64.OpenSubKey("$uninstRoot\$testAppId`_is1")) { "A test copy of Empty Void is installed for all users: uninstall it first"; exit 2 }
$useCopies = $TestCopies -or [bool]$machineKey

if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
New-Item -ItemType Directory -Force $s | Out-Null

# --- installers under test
if ($useCopies) {
    $appId = $testAppId; $upgradeCode = $testUpgradeCode
    if ($machineKey) { "Empty Void is installed for all users ($($machineKey.GetValue('InstallLocation'))): it is left alone" }
    "Testing copies of the installers with a test identity ($testAppId)"
    $identityIss = @("/DAppId=$testAppId", "/DAppName=$testAppId", "/DMsiUpgradeCode=$testUpgradeCode")
    $identityWxs = @("-d", "InnoAppId=$testAppId", "-d", "UpgradeCode=$testUpgradeCode", "-d", "ProductName=$testAppId")
    & iscc /Q "/DAppVersion=$version" "/DBundleDir=$bundleSrc" @identityIss "/O$tmp" "/Ftest" "$Repo\installer.iss" | Out-Null
    $exe = "$tmp\test.exe"
    & wix build -arch x64 -ext WixToolset.UI.wixext -d ProductVersion=$version @identityWxs "$Repo\installer.wxs" $fragment -o "$tmp\a.msi" | Out-Null
} else {
    $appId = $realAppId; $upgradeCode = $realUpgradeCode; $identityWxs = @()
    "Testing the real installers in build\Release"
    $exe = $realExe
    Copy-Item $realMsi "$tmp\a.msi"
}
$innoKey = Get-UserKey $appId
# second MSI build at the same version (new ProductCode), to test same-version upgrade
& wix build -arch x64 -ext WixToolset.UI.wixext -d ProductVersion=$version @identityWxs "$Repo\installer.wxs" $fragment -o "$tmp\b.msi" | Out-Null
# pre-fix layout installer (uninstaller inside the bundle), same AppId, older version
@"
[Setup]
AppId=$appId
AppName=$appId
AppVersion=0.9.0
DefaultDirName={autocf}\VST3\EmptyVoid.vst3
OutputBaseFilename=old
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UsedUserAreasWarning=no
DisableProgramGroupPage=yes
[Files]
Source: "$bundleSrc\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs
"@ | Set-Content -Encoding utf8 "$tmp\old.iss"
& iscc /Q "/O$tmp" "$tmp\old.iss" | Out-Null
foreach ($f in $exe, "$tmp\a.msi", "$tmp\b.msi", "$tmp\old.exe") {
    if (-not (Test-Path $f)) { "Could not build $f (is iscc/wix on PATH?)"; exit 2 } }

$devCopy = "$Repo\build\installer_test_devcopy.vst3"   # the copy COPY_PLUGIN_AFTER_BUILD put there
if (Test-Path $b) { if (Test-Path $devCopy) { Remove-Item -Recurse -Force $devCopy }; Move-Item $b $devCopy }
$otherPlugins = @(Get-ChildItem $vst -ErrorAction SilentlyContinue | ForEach-Object Name)
"preconditions"
Test-CleanState "start"

if ($machineKey) {
    "0. Real installers refuse a per-user install while Empty Void is installed for all users"
    $r = Invoke-Exe $realExe "/CURRENTUSER" "0a"
    Test-Check ".exe: exit 1" ($r -eq 1) "exit $r"
    Test-Check ".exe: log shows the all-users message" (Test-LogHas "0a" "already installed for all users")
    Test-Check ".exe: no per-user install" (-not (Test-Path (Get-UserKey $realAppId)))
    $r = Invoke-Msi "/i" $realMsi "0b"
    Test-Check ".msi: exit 1603" ($r -eq 1603) "exit $r"
    Test-Check ".msi: log shows the Inno message" (Test-LogHas "0b" "already installed by the Empty Void setup program")
    Test-Check ".msi: no product registered" ((Get-MsiProducts $realUpgradeCode).Count -eq 0)
    Test-Check "all-users install untouched" ([bool]$hklm64.OpenSubKey("$uninstRoot\$realAppId`_is1"))
    Test-Check "bundle not created" (-not (Test-Path $b))
}

"1. MSI install"
$r = Invoke-Msi "/i" "$tmp\a.msi" "1"
Test-Check "exit 0" ($r -eq 0) "exit $r"
Test-Check "bundle has exactly the plugin files" (Test-BundleExact) ((Get-BundleFiles) -join ", ")
Test-Check "one MSI product registered" ((Get-MsiProducts).Count -eq 1)
Test-Check "HKCU component values written" (Test-Path $compReg)
$pc1 = @(Get-MsiProducts)[0]

"2. Same-version rebuilt MSI replaces the installed one"
$r = Invoke-Msi "/i" "$tmp\b.msi" "2"
Test-Check "exit 0" ($r -eq 0) "exit $r"
$p = @(Get-MsiProducts)
Test-Check "still one MSI product, new ProductCode" ($p.Count -eq 1 -and $p[0] -ne $pc1) "before $pc1, after $($p -join ',')"
Test-Check "bundle intact" (Test-BundleExact)

"3. Inno refuses while the MSI is installed"
$r = Invoke-Exe $exe "/CURRENTUSER" "3"
Test-Check "exit 1" ($r -eq 1) "exit $r"
Test-Check "no Inno uninstall key" (-not (Test-Path $innoKey))
Test-Check "log shows MSI message" (Test-LogHas "3" "MSI installer")

"4. MSI uninstall"
$r = Invoke-Msi "/x" "$tmp\b.msi" "4"
Test-Check "exit 0" ($r -eq 0) "exit $r"
Test-CleanState "after MSI uninstall"

"5. Inno per-user install"
$r = Invoke-Exe $exe "/CURRENTUSER" "5"
Test-Check "exit 0" ($r -eq 0) "exit $r"
Test-Check "bundle has exactly the plugin files (no uninstaller inside)" (Test-BundleExact) ((Get-BundleFiles) -join ", ")
Test-Check "uninstaller in $uninstDir" (Test-Path "$uninstDir\unins000.exe")
Test-Check "uninstall key points there" ((Test-Path $innoKey) -and (Get-ItemProperty $innoKey).UninstallString -like "*Programs\EmptyVoid\unins000.exe*")
Test-Check "Start menu shortcut" (Test-Path $shortcut)

"6. MSI refuses while Inno is installed"
$r = Invoke-Msi "/i" "$tmp\a.msi" "6"
Test-Check "exit 1603" ($r -eq 1603) "exit $r"
Test-Check "log shows Inno message" (Test-LogHas "6" "already installed by the Empty Void setup program")
Test-Check "no MSI product registered" ((Get-MsiProducts).Count -eq 0)

"7. Inno reinstall of the same version"
$r = Invoke-Exe $exe "/CURRENTUSER" "7"
Test-Check "exit 0" ($r -eq 0) "exit $r"
Test-Check "bundle intact" (Test-BundleExact)

"8. Inno uninstall"
if (Test-Path "$uninstDir\unins000.exe") { $r = Invoke-Exe "$uninstDir\unins000.exe" "" "8"; Start-Sleep 3 } else { $r = "no uninstaller" }
Test-Check "exit 0" ($r -eq 0) "exit $r"
Test-CleanState "after Inno uninstall"
Test-Check "Start menu shortcut removed" (-not (Test-Path $shortcut))
# STTek is shared with other sttek.com plugins (Metronomicon): it goes only when nothing else is in it
Test-Check "Start menu folder removed unless shared" ((-not (Test-Path $startMenu)) -or @(Get-ChildItem $startMenu).Count -gt 0)

"9. Upgrade from the old layout (uninstaller inside the bundle)"
$r = Invoke-Exe "$tmp\old.exe" "/CURRENTUSER" "9a"
Test-Check "old installer: exit 0, uninstaller inside bundle" ($r -eq 0 -and (Test-Path "$b\unins000.exe")) "exit $r"
$r = Invoke-Exe $exe "/CURRENTUSER" "9b"
Test-Check "new installer: exit 0" ($r -eq 0) "exit $r"
Test-Check "old uninstaller removed from bundle" (Test-BundleExact) ((Get-BundleFiles) -join ", ")
Test-Check "version updated to $version" ((Test-Path $innoKey) -and (Get-ItemProperty $innoKey).DisplayVersion -eq $version)
# whichever uninstaller the key points to: the new one, or the old in-bundle one if the upgrade failed
$un = if (Test-Path $innoKey) { (Get-ItemProperty $innoKey).UninstallString.Trim('"') } else { $null }
if ($un -and (Test-Path $un)) { $r = Invoke-Exe $un "" "9c"; Start-Sleep 3 } else { $r = "no uninstaller" }
Test-Check "uninstall: exit 0" ($r -eq 0) "exit $r"
Test-CleanState "after upgrade + uninstall"

# --- teardown (logs are kept)
Remove-Item -Force "$tmp\*.msi", "$tmp\*.exe", "$tmp\*.wixpdb", "$tmp\old.iss" -ErrorAction SilentlyContinue
if (Test-Path $devCopy) {
    if (Test-Path $b) { "WARNING: $b still exists; the dev copy is left at $devCopy" }
    else { New-Item -ItemType Directory -Force $vst | Out-Null; Move-Item $devCopy $b } }
if ((Test-Path $innoKey) -or (Get-MsiProducts).Count -gt 0) { "WARNING: something is still installed for the current user ($appId): uninstall it from Settings > Apps" }
""
if ($script:fail) { "FAILED: $($script:fail) check(s)"; exit 1 } else { "ALL INSTALLER CHECKS PASSED"; exit 0 }
