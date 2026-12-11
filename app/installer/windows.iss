#ifndef AppVersion
  #define AppVersion "0.23.0"
#endif
#define AppName "INGENIUM EDU AI"
#define AppExeName "ingenium_edu_ai.exe"

[Setup]
AppId={{A55E73B8-728B-4A21-ACAF-6E26897650A3}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=INGENIUM EDU AI
AppPublisherURL=https://github.com/shodialid7-ctrl/ingenium-edu-ai
DefaultDirName={localappdata}\Programs\INGENIUM EDU AI
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=..\build\installer
OutputBaseFilename=INGENIUM-EDU-AI-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExeName}
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{userprograms}\INGENIUM EDU AI"; Filename: "{app}\{#AppExeName}"; WorkingDir: "{app}"
Name: "{userdesktop}\INGENIUM EDU AI"; Filename: "{app}\{#AppExeName}"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExeName}"; Description: "{cm:LaunchProgram,INGENIUM EDU AI}"; Flags: nowait postinstall skipifsilent
