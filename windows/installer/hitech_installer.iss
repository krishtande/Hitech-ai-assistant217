; Inno Setup Script for HiTech Luxury AI Assistant
; Generates single-file standalone installer for Windows 10/11 (x64)

#define MyAppName "HiTech Luxury AI Assistant"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "HiTech Intelligence Systems Inc."
#define MyAppURL "https://hitech-intelligence.internal"
#define MyAppExeName "hitech.exe"

[Setup]
AppId={{9F573C62-4D3B-4A42-9AE2-8F5E9482A026}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
DefaultDirName={autopf}\HiTech
DefaultGroupName={#MyAppName}
AllowNoIcons=yes
LicenseFile=..\..\docs\PRIVACY_POLICY.md
OutputDir=..\..\build\windows\installer
OutputBaseFilename=HiTech_Setup_v{#MyAppVersion}
SetupIconFile=..\runner\resources\app_icon.ico
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "startupicon"; Description: "Launch HiTech silently in tray at Windows startup"; GroupDescription: "Residency Options:"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon
Name: "{userstartup}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Parameters: "--minimized"; Tasks: startupicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
