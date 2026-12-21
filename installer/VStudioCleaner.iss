; Inno Setup 6 script - classic installer that also runs on Windows 7 SP1.
; Built by .github/workflows/release.yml:
;   ISCC /DAppVersion=1.2.3 /DSourceDir=<publish dir> /DOutputDir=<dist dir> installer\VStudioCleaner.iss

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\VStudioCleaner\bin\Release\net48"
#endif
#ifndef OutputDir
  #define OutputDir "..\dist"
#endif

#define AppName      "VStudio Cleaner"
#define AppExe       "VStudioCleaner.exe"
#define AppPublisher "LanDen Labs - Dennis Lang"
#define AppUrl       "https://landenlabs.com/cs_vstudiocleaner/vstudiocleaner.html"
; Must match the assembly Product (also used by the app for its registry keys).
#define ShellKeyName "VStudio Cleaner x64"

[Setup]
AppId={{6E0B7C1A-3F55-4F4E-9C7A-5B0D2A8E1C41}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppUrl}
AppSupportURL={#AppUrl}
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\LanDenLabs\VStudioCleaner
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\{#AppExe}
SetupIconFile=..\VStudioCleaner\VstudioCleaner.ico
OutputDir={#OutputDir}
OutputBaseFilename=VStudioCleaner-{#AppVersion}-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
; Per-user install by default (no UAC prompt); user may choose all-users.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; AnyCPU .NET exe: install to the native Program Files on 64-bit Windows.
ArchitecturesInstallIn64BitMode=x64compatible
; Windows 7 SP1 or newer (same floor as .NET Framework 4.8).
MinVersion=6.1sp1

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\{#AppExe}";        DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\{#AppExe}.config"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\readme.md";                  DestDir: "{app}"; Flags: ignoreversion isreadme

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}";  Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
// .NET Framework 4.8 = Release >= 528040. Present on Windows 10 1903+ / 11; Windows 7, 8.1 and
// older Windows 10 may need it installed first.
function IsDotNet48Installed(): Boolean;
var
  release: Cardinal;
begin
  Result := RegQueryDWordValue(HKLM, 'SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full', 'Release', release)
            and (release >= 528040);
end;

function InitializeSetup(): Boolean;
var
  errCode: Integer;
begin
  Result := True;
  if not IsDotNet48Installed() then
  begin
    if MsgBox('VStudio Cleaner requires Microsoft .NET Framework 4.8, which was not found.' + #13#10 + #13#10 +
              'Open the Microsoft download page now? (Setup will continue; install .NET 4.8 before running the app.)',
              mbConfirmation, MB_YESNO) = IDYES then
      ShellExec('open', 'https://dotnet.microsoft.com/download/dotnet-framework/net48', '', '', SW_SHOWNORMAL, ewNoWait, errCode);
  end;
end;

// Remove the optional Explorer "Folder" context menu verb the app can register (Options menu).
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    RegDeleteKeyIncludingSubkeys(HKCU, 'Software\Classes\Folder\shell\{#ShellKeyName}');
    if IsAdminInstallMode() then
      RegDeleteKeyIncludingSubkeys(HKLM, 'Software\Classes\Folder\shell\{#ShellKeyName}');
  end;
end;
