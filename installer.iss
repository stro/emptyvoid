; AppVersion and BundleDir are passed by CMake; these defaults are for running iscc by hand from the repo root
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef BundleDir
  #define BundleDir "build\EmptyVoid_artefacts\Release\VST3\EmptyVoid.vst3"
#endif

; Product identity. Only scripts\test-installers.ps1 overrides these (/DAppId= /DAppName= /DMsiUpgradeCode=),
; to build test copies that don't see a real install; releases always use the defaults.
; AppId names the uninstall registry key ("<AppId>_is1"). It equals the old implicit value (AppName), so
; existing installs are upgraded in place. Never change the default; installer.wxs looks for this key too.
#ifndef AppId
  #define AppId "Empty Void VST3"
#endif
#ifndef AppName
  #define AppName "Empty Void VST3"
#endif
; UpgradeCode of the MSI built from installer.wxs; used to refuse installing over it
#ifndef MsiUpgradeCode
  #define MsiUpgradeCode "{1848ABAF-5041-4633-83A5-49AA0F5F9236}"
#endif

[Setup]
AppId={#AppId}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=sttek.com
AppPublisherURL=https://sttek.com
AppSupportURL=https://sttek.com
AppUpdatesURL=https://sttek.com
DefaultDirName={autocf}\VST3\EmptyVoid.vst3
DefaultGroupName=STTek
AllowNoIcons=yes
OutputBaseFilename=EmptyVoid-Installer-{#AppVersion}
Compression=lzma
SolidCompression=yes
WizardStyle=modern
LicenseFile=License.rtf
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; "admin" + dialog = Inno's built-in "install for all users (recommended) / only for me" prompt.
; {autocf} resolves to C:\Program Files\Common Files (all users) or %LOCALAPPDATA%\Programs\Common (per-user).
; All users is the default because every VST3 host scans Common Files\VST3; not all scan the per-user folder.
; Silent installs without /ALLUSERS or /CURRENTUSER are all-users and need elevation.
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog
UsedUserAreasWarning=no
; Keep unins000.exe/.dat out of the VST3 bundle: hosts and validators expect only the plugin in there.
; Resolves to %LOCALAPPDATA%\Programs\EmptyVoid (per-user) or C:\Program Files\EmptyVoid (all users).
UninstallFilesDir={autopf}\EmptyVoid
UninstallDisplayIcon={app}\Contents\x86_64-win\EmptyVoid.vst3
DisableDirPage=no
DisableProgramGroupPage=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[InstallDelete]
; Early 1.0.0 builds put the uninstaller inside the bundle; remove it when upgrading
Type: files; Name: "{app}\unins???.*"

[UninstallDelete]
; Inno removes only the folders it created. After an upgrade over an older install, the bundle folders
; already existed, so they would be left behind empty (and hosts would find an empty EmptyVoid.vst3).
; Deepest first; dirifempty never deletes anything a user put there.
Type: dirifempty; Name: "{app}\Contents\x86_64-win"
Type: dirifempty; Name: "{app}\Contents\Resources"
Type: dirifempty; Name: "{app}\Contents"
Type: dirifempty; Name: "{app}"

[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Uninstall Empty Void VST3"; Filename: "{uninstallexe}"

[Code]
const
  UninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#AppId}_is1';

function MsiEnumRelatedProducts(UpgradeCode: String; Reserved: Cardinal; Index: Cardinal;
  ProductCode: String): Cardinal;
  external 'MsiEnumRelatedProductsW@msi.dll stdcall';

function MsiIsInstalled: Boolean;
var
  ProductCode: String;
begin
  ProductCode := StringOfChar(#0, 39);
  Result := MsiEnumRelatedProducts('{#MsiUpgradeCode}', 0, 0, ProductCode) = 0;
end;

function InitializeSetup: Boolean;
begin
  Result := True;

  { The MSI and this installer would own the same files: uninstalling one would delete the plugin
    while the other still lists it as installed }
  if MsiIsInstalled then
  begin
    SuppressibleMsgBox('Empty Void is already installed by the Empty Void MSI installer.' + #13#10#13#10 +
      'Uninstall it from Settings > Apps first, then run this setup again.', mbError, MB_OK, IDOK);
    Result := False;
    Exit;
  end;

  { An install in the other scope would leave two copies with the same VST3 class ID,
    and hosts may load either one }
  if IsAdminInstallMode and RegKeyExists(HKEY_CURRENT_USER, UninstallKey) then
  begin
    SuppressibleMsgBox('Empty Void is already installed for the current user only.' + #13#10#13#10 +
      'Uninstall it from Settings > Apps first, or run this setup again and choose "Install for me only".',
      mbError, MB_OK, IDOK);
    Result := False;
  end
  else if (not IsAdminInstallMode) and RegKeyExists(HKLM64, UninstallKey) then
  begin
    SuppressibleMsgBox('Empty Void is already installed for all users.' + #13#10#13#10 +
      'Uninstall it from Settings > Apps first, or run this setup again and choose "Install for all users".',
      mbError, MB_OK, IDOK);
    Result := False;
  end;
end;
