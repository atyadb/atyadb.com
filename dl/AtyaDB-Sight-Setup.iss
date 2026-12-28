; AtyaDB Sight - Windows installer (Inno Setup 6)
; -----------------------------------------------------------------------------
; Produces a double-click AtyaDB-Sight-Setup.exe for clients. It does NOT bundle
; the app source - it drives the existing install.ps1, which pulls the compiled,
; closed-source Docker image (atyadb/atyadb-sight) and runs it as a container.
;
; BUILD:
;   1. Install Inno Setup 6  (https://jrsoftware.org/isdl.php)
;   2. Put this .iss next to install.ps1 (this dl/ folder).
;   3. Compile:  "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" AtyaDB-Sight-Setup.iss
;      -> Output\AtyaDB-Sight-Setup-<version>.exe
;
; CODE SIGNING (recommended, avoids SmartScreen warnings): configure a sign tool in
; Inno Setup, then uncomment the SignTool line below. Example one-time setup in the IDE:
;   Tools > Configure Sign Tools... add:  signtool  ->  signtool.exe sign /fd sha256 /a /tr http://timestamp.digicert.com /td sha256 $f
;
; OFFLINE/AIR-GAPPED: build a bundle first ( .\install.ps1 bundle ), drop the
; atyadb-sight-bundle-<ver>.tgz into this folder, and uncomment the bundle lines in
; [Files] and in CurStepChanged below to install from it with no internet.
; -----------------------------------------------------------------------------

#define AppName        "AtyaDB Sight"
#define AppVersion     "6.9.0"
#define AppPublisher   "AtyaDB"
#define AppURL         "https://atyadb.com"
#define AppPort        "8080"
#define LocalURL       "http://localhost:" + AppPort + "/"
#define InstallPs1     "install.ps1"
; #define OfflineBundle "atyadb-sight-bundle-6.9.0.tgz"

[Setup]
AppId={{B6E2F5A1-0D3C-4E2A-9A77-ATYADBSIGHT01}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}
DefaultDirName={autopf}\AtyaDB Sight
DefaultGroupName=AtyaDB Sight
DisableProgramGroupPage=yes
UninstallDisplayName=AtyaDB Sight
UninstallDisplayIcon={app}\install.ps1
OutputDir=Output
OutputBaseFilename=AtyaDB-Sight-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesInstallIn64BitMode=x64
; SignTool=signtool

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional icons:"

[Files]
Source: "{#InstallPs1}"; DestDir: "{app}"; Flags: ignoreversion
; Source: "{#OfflineBundle}"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\Open AtyaDB Sight"; Filename: "{#LocalURL}"
Name: "{group}\Uninstall AtyaDB Sight"; Filename: "{uninstallexe}"
Name: "{autodesktop}\AtyaDB Sight"; Filename: "{#LocalURL}"; Tasks: desktopicon

[Run]
; Offer to open the app once the container is up.
Filename: "{#LocalURL}"; Description: "Open AtyaDB Sight now"; Flags: postinstall shellexec nowait

[UninstallRun]
; Remove the container on uninstall (the data volume is kept, per install.ps1).
Filename: "powershell.exe"; \
  Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\{#InstallPs1}"" uninstall"; \
  Flags: runhidden; RunOnceId: "RemoveAtyadbSightContainer"

[Code]
// Returns True only if the Docker CLI is present AND the daemon answers (needed to pull/run).
function DockerUp(): Boolean;
var RC: Integer;
begin
  Result := Exec('cmd.exe', '/C docker version >nul 2>&1', '', SW_HIDE, ewWaitUntilTerminated, RC) and (RC = 0);
end;

function InitializeSetup(): Boolean;
var RC: Integer;
begin
  Result := True;
  if not DockerUp() then
  begin
    if MsgBox('AtyaDB Sight runs inside Docker, but Docker Desktop was not found or is not running.' + #13#10 + #13#10 +
              'Install Docker Desktop (or start it if it is already installed), then run this setup again.' + #13#10 + #13#10 +
              'Open the Docker Desktop download page now?',
              mbConfirmation, MB_YESNO) = IDYES then
      ShellExec('open', 'https://docs.docker.com/desktop/install/windows-install/', '', '', SW_SHOW, ewNoWait, RC);
    Result := False;
  end;
end;

// After files are copied, pull the image and start the container via install.ps1.
procedure CurStepChanged(CurStep: TSetupStep);
var
  RC: Integer;
  Params: String;
begin
  if CurStep = ssPostInstall then
  begin
    Params := '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\{#InstallPs1}') +
              '" install -Port {#AppPort}';
    // OFFLINE: append the bundle instead of pulling over the internet:
    // Params := Params + ' -Offline "' + ExpandConstant('{app}\{#OfflineBundle}') + '"';

    WizardForm.StatusLabel.Caption := 'Downloading and starting AtyaDB Sight (this can take a few minutes)...';
    if not Exec('powershell.exe', Params, '', SW_SHOW, ewWaitUntilTerminated, RC) then
      RC := -1;
    if RC <> 0 then
      MsgBox('AtyaDB Sight was installed, but the container could not be started (exit code ' + IntToStr(RC) + ').' + #13#10 + #13#10 +
             'Make sure Docker Desktop is running, then either re-run this installer or open PowerShell in' + #13#10 +
             ExpandConstant('{app}') + ' and run:   .\install.ps1 install',
             mbError, MB_OK);
  end;
end;
