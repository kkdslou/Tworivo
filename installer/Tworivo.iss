#define MyAppName "Tworivo"
#define MyAppVersion "0.16.0"
#define MyAppExeName "tworivo.exe"

[Setup]
AppId={{E3801CB4-77DA-4DD9-9615-E923C11161CA}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=Tworivo
AppPublisherURL=https://github.com/kkdslou/Tworivo
DefaultDirName={localappdata}\Programs\Tworivo
DefaultGroupName=Tworivo
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=output
OutputBaseFilename=Tworivo-Setup
SetupIconFile=..\assets\tray.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
VersionInfoVersion=0.16.0.0

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "payload\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "START-HERE.txt"

[Icons]
Name: "{userprograms}\Tworivo"; AppUserModelID: "com.tworivo.desktop"; Filename: "{app}\{#MyAppExeName}"; WorkingDir: "{app}"
Name: "{userdesktop}\Tworivo"; Filename: "{app}\{#MyAppExeName}"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,Tworivo}"; Flags: nowait postinstall skipifsilent
