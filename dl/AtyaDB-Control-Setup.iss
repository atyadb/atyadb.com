; AtyaDB Control - Windows installer (Inno Setup 6)
; -----------------------------------------------------------------------------
; Produces a double-click AtyaDB-Control-Setup.exe for clients. It does NOT bundle
; the app source - it drives the existing install-control.ps1, which pulls the
; compiled, closed-source Docker image (atyadb/atyadb-control) and runs the container.
;
; BUILD:
;   1. Install Inno Setup 6  (https://jrsoftware.org/isdl.php)
;   2. Put this .iss next to install-control.ps1 (this dl/ folder).
;   3. Compile:  "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" AtyaDB-Control-Setup.iss
;      -> Output\AtyaDB-Control-Setup-<version>.exe
;
; CODE SIGNING (recommended): configure a sign tool in Inno Setup and uncomment SignTool below.
;
; OFFLINE/AIR-GAPPED: build a bundle ( .\install-control.ps1 bundle ), drop the
; atyadb-control-bundle-<ver>.tgz here, and uncomment the bundle lines in [Files] and
; CurStepChanged below.
; -----------------------------------------------------------------------------

#define AppName        "AtyaDB Control"
#define AppVersion     "0.18.0"
#define AppPublisher   "AtyaDB"
#define AppURL         "https://atyadb.com"
#define AppPort        "8090"
#define LocalURL       "http://localhost:" + AppPort + "/"
#define InstallPs1     "install-control.ps1"
; #define OfflineBundle "atyadb-control-bundle-0.18.0.tgz"

[Setup]
AppId={{C7F3A6B2-1E4D-4F3B-8B88-ATYADBCTRL001}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}
DefaultDirName={autopf}\AtyaDB Control
DefaultGroupName=AtyaDB Control
DisableProgramGroupPage=yes
UninstallDisplayName=AtyaDB Control
UninstallDisplayIcon={app}\install-control.ps1
OutputDir=Output
OutputBaseFilename=AtyaDB-Control-Setup-{#AppVersion}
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
Name: "{group}\Open AtyaDB Control"; Filename: "{#LocalURL}"
Name: "{group}\Uninstall AtyaDB Control"; Filename: "{uninstallexe}"
Name: "{autodesktop}\AtyaDB Control"; Filename: "{#LocalURL}"; Tasks: desktopicon

[Run]
Filename: "{#LocalURL}"; Description: "Open AtyaDB Control now"; Flags: postinstall shellexec nowait

[UninstallRun]
Filename: "powershell.exe"; \
  Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\{#InstallPs1}"" uninstall"; \
  Flags: runhidden; RunOnceId: "RemoveAtyadbControlContainer"

[Code]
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
    if MsgBox('AtyaDB Control runs inside Docker, but Docker Desktop was not found or is not running.' + #13#10 + #13#10 +
              'Install Docker Desktop (or start it if it is already installed), then run this setup again.' + #13#10 + #13#10 +
              'Open the Docker Desktop download page now?',
              mbConfirmation, MB_YESNO) = IDYES then
      ShellExec('open', 'https://docs.docker.com/desktop/install/windows-install/', '', '', SW_SHOW, ewNoWait, RC);
    Result := False;
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  RC: Integer;
  Params: String;
begin
  if CurStep = ssPostInstall then
  begin
    Params := '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\{#InstallPs1}') +
              '" install -Port {#AppPort}';
    // OFFLINE: Params := Params + ' -Offline "' + ExpandConstant('{app}\{#OfflineBundle}') + '"';

    WizardForm.StatusLabel.Caption := 'Downloading and starting AtyaDB Control (this can take a few minutes)...';
    if not Exec('powershell.exe', Params, '', SW_SHOW, ewWaitUntilTerminated, RC) then
      RC := -1;
    if RC <> 0 then
      MsgBox('AtyaDB Control was installed, but the container could not be started (exit code ' + IntToStr(RC) + ').' + #13#10 + #13#10 +
             'Make sure Docker Desktop is running, then either re-run this installer or open PowerShell in' + #13#10 +
             ExpandConstant('{app}') + ' and run:   .\install-control.ps1 install',
             mbError, MB_OK);
  end;
end;
