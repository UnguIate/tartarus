#define AppName "Tartarus Deck Companion"
#define AppExe "TartarusDeckCompanion.exe"
#define DriverExe "ViGEmBus_1.22.0_x64_x86_arm64.exe"

[Setup]
AppId={{BF3124FB-8258-4D4F-A2BE-8622F2A563CE}
AppName={#AppName}
AppVersion={#AppVersion}
VersionInfoVersion={#AppVersion}
AppPublisher=Tartarus Deck
AppPublisherURL=https://github.com/UnguIate/tartarus
DefaultDirName={userpf}\{#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
MinVersion=10.0.17763
SetupIconFile=..\Windows\TartarusDeck.ico
UninstallDisplayIcon={app}\{#AppExe}
OutputBaseFilename=TartarusDeckCompanion-Setup-Windows-x64
WizardStyle=modern
Compression=lzma2/fast
SolidCompression=yes
UsePreviousTasks=no
RestartApplications=no

[Tasks]
Name: "steeringdriver"; Description: "Install the ViGEmBus driver for WoW steering"; GroupDescription: "Optional driver (requires administrator approval)"; Check: not HasSteeringDriver

[Files]
Source: "{#DriverFile}"; DestName: "{#DriverExe}"; Flags: dontcopy
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{userprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"

[Run]
Filename: "{app}\{#AppExe}"; Description: "Open Tartarus Deck Companion"; Flags: postinstall nowait skipifsilent; Check: CanLaunchCompanion

[Code]
const
  DriverHash = '89220A7865076B342892F98865F3499FB7C4CFD673159E89D352C360FD014C6A';

var
  DriverNeedsRestart: Boolean;

function CanLaunchCompanion: Boolean;
begin
  Result := not DriverNeedsRestart;
end;

function HasSteeringDriver: Boolean;
var
  StartType, VersionMS, VersionLS: Cardinal;
begin
  // The final 1.22.0 setup ships the 1.21.442.0 driver binary.
  Result := RegQueryDWordValue(HKLM64, 'SYSTEM\CurrentControlSet\Services\ViGEmBus',
    'Start', StartType) and (StartType < 4) and
    GetVersionNumbers(ExpandConstant('{sysnative}\drivers\ViGEmBus.sys'), VersionMS, VersionLS) and
    (ComparePackedVersion(PackVersionNumbers(VersionMS, VersionLS), PackVersionComponents(1, 21, 442, 0)) >= 0);
end;

function InstallDriver: String;
var
  DriverPath: String;
  DriverLock: TFileStream;
  Code: Integer;
begin
  Result := '';
  ExtractTemporaryFile('{#DriverExe}');
  DriverPath := ExpandConstant('{tmp}\{#DriverExe}');
  // Keep the verified executable locked against replacement through the UAC prompt.
  DriverLock := TFileStream.Create(DriverPath, fmOpenRead or fmShareDenyWrite);
  try
    if CompareText(GetSHA256OfFile(DriverPath), DriverHash) <> 0 then
      Result := 'The driver failed its integrity check. Download the companion installer again.'
    else if not ShellExec('runas', DriverPath, '/exenoui /qn /norestart', ExpandConstant('{win}'),
      SW_SHOWNORMAL, ewWaitUntilTerminated, Code) then begin
      if Code = 1223 then
        Result := 'Administrator approval for the steering driver was cancelled.'
      else
        Result := 'Windows could not start the steering driver installer. ' + SysErrorMessage(Code);
    end else begin
      Log(Format('ViGEmBus setup returned %d.', [Code]));
      case Code of
        0: if not HasSteeringDriver then
             Result := 'Windows has not registered the steering driver yet. An older driver may need a second installation pass.';
        1641, 3010: DriverNeedsRestart := True;
        1602: Result := 'The steering driver installation was cancelled.';
      else
        Result := Format('The steering driver installer returned error %d. %s', [Code, SysErrorMessage(Code)]);
      end;
    end;
  finally
    DriverLock.Free;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if HasSteeringDriver then
    Log('Reusing the installed ViGEmBus steering driver.')
  else if WizardIsTaskSelected('steeringdriver') and not DriverNeedsRestart then begin
    try
      Result := InstallDriver;
    except
      Result := 'The steering driver could not be installed. ' + GetExceptionMessage;
    end;
    if Result <> '' then begin
      Log(Result);
      Result := Result + #13#10#13#10 +
        'Go back to retry, or clear the steering driver option to install the companion for calibration only.';
    end;
  end else
    Log('Skipped optional steering driver installation.');
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpFinished then begin
    if DriverNeedsRestart then
      WizardForm.FinishedLabel.Caption := 'The companion is installed. Restart Windows before enabling WoW steering.'
    else if HasSteeringDriver then
      WizardForm.FinishedLabel.Caption := 'The companion and steering driver are ready. Open the companion to calibrate your stick.'
    else
      WizardForm.FinishedLabel.Caption := 'The companion is ready for calibration. Run Setup again to add the driver for WoW steering.';
  end;
end;

function GetCustomSetupExitCode: Integer;
begin
  if DriverNeedsRestart then Result := 3010 else Result := 0;
end;
