; Inno Setup script for the Windows installer (docs/releasing.md). Built by scripts/release-windows.ps1:
;   iscc /DAppVersion=0.1.1 /DSourceDir=<flutter Release folder> /DOutDir=<out> installer\windows\muslimn.iss
; Installs per user (no administrator prompt) into %LOCALAPPDATA%\Programs\Muslimn.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\app\build\windows\x64\runner\Release"
#endif
#ifndef OutDir
  #define OutDir "..\..\out\release"
#endif

[Setup]
AppId={{6B0F3C1E-4A57-4D0E-9C55-5D7A2E1B8F42}
AppName=Muslimn
AppVersion={#AppVersion}
AppPublisher=Feeef
AppPublisherURL=https://muslimn.apps.feeef.dev
AppSupportURL=https://muslimn.apps.feeef.dev
DefaultDirName={autopf}\Muslimn
DefaultGroupName=Muslimn
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutDir}
OutputBaseFilename=Muslimn-{#AppVersion}-windows-x64
SetupIconFile=..\..\app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\Muslimn.exe
WizardStyle=modern
WizardImageFile=wizard.bmp
WizardSmallImageFile=wizard_small.bmp
Compression=lzma2/max
SolidCompression=yes
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Muslimn"; Filename: "{app}\Muslimn.exe"
Name: "{autodesktop}\Muslimn"; Filename: "{app}\Muslimn.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Muslimn.exe"; Description: "{cm:LaunchProgram,Muslimn}"; Flags: nowait postinstall skipifsilent
