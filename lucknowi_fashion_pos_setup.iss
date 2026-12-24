#define MyAppName "Lucknowi Fashion POS"
#define MyAppVersion "1.0.0"
  #define MyAppPublisher "Lucknowi Fashion"
  #define MyAppExeName "lucknowi_fashion_pos.exe"

  [Setup]
  AppId={{8A4B4F0A-7C42-4A92-9B75-5B2E8D2C1F01}
  AppName={#MyAppName}
  AppVersion={#MyAppVersion}
  AppPublisher={#MyAppPublisher}
  DefaultDirName={autopf}\Lucknowi Fashion POS
  DefaultGroupName=Lucknowi Fashion POS
  OutputDir=installer
  OutputBaseFilename=Lucknowi_Fashion_POS_Setup
  Compression=lzma
  SolidCompression=yes
  ArchitecturesAllowed=x64compatible
  ArchitecturesInstallIn64BitMode=x64compatible
  WizardStyle=modern
  UninstallDisplayName=Lucknowi Fashion POS
  Uninstallable=yes
  
  [Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

  [Icons]
Name: "{autodesktop}\Lucknowi Fashion POS"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Lucknowi Fashion POS"; Filename: "{app}\{#MyAppExeName}"

  [Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Launch Lucknowi Fashion POS"; Flags: nowait postinstall skipifsilent