unit Infrastructure.ProfileStore;

interface

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.JSON,
  System.Generics.Defaults, System.Generics.Collections, Domain.Model,
  Infrastructure.Logging;

type
  EProfileStoreError = class(Exception);
  EProfileVersionError = class(EProfileStoreError);

  TProfileStore = class
  private
    FRoot: string;
    function ProfilePath: string;
    function CorruptProfilePath: string;
    function BackupDirectory: string;
  public
    constructor Create(const RootOverride: string = '');
    function Load: TProfile;
    procedure Save(const Profile: TProfile);
    procedure CreateRestorePoint;
    property Root: string read FRoot;
  end;

implementation

constructor TProfileStore.Create(const RootOverride: string);
var
  LocalAppData: string;
begin
  inherited Create;
  if RootOverride <> '' then
    FRoot := RootOverride
  else
  begin
    LocalAppData := GetEnvironmentVariable('LOCALAPPDATA');
    if LocalAppData = '' then
      LocalAppData := TPath.GetHomePath;
    FRoot := TPath.Combine(LocalAppData, 'ICOStart\profiles\default');
  end;
end;

function TProfileStore.ProfilePath: string;
begin
  Result := TPath.Combine(FRoot, 'profile.json');
end;

function TProfileStore.CorruptProfilePath: string;
begin
  Result := TPath.Combine(FRoot, 'profile.corrupt.' +
    FormatDateTime('yyyymmdd-hhnnss', Now) + '.json');
end;

function TProfileStore.BackupDirectory: string;
begin
  Result := TPath.Combine(FRoot, 'backups');
end;

procedure TProfileStore.CreateRestorePoint;
var
  Destination: string;
  Files: TArray<string>;
  Index: Integer;
begin
  if not TFile.Exists(ProfilePath) then Exit;
  TDirectory.CreateDirectory(BackupDirectory);
  Destination := TPath.Combine(BackupDirectory,
    'profile-' + FormatDateTime('yyyymmdd-hhnnss-zzz', Now) + '.json');
  TFile.Copy(ProfilePath, Destination, False);
  Files := TDirectory.GetFiles(BackupDirectory, 'profile-*.json');
  TArray.Sort<string>(Files, TComparer<string>.Default);
  for Index := 0 to Length(Files) - 21 do
    TFile.Delete(Files[Index]);
end;

function TProfileStore.Load: TProfile;
var
  Text: string;
  Value: TJSONValue;
  SchemaValue: TJSONValue;
begin
  Result := TProfile.Create;
  if not TFile.Exists(ProfilePath) then
  begin
    Result.EnsureDefaults;
    Exit;
  end;
  Text := TFile.ReadAllText(ProfilePath, TEncoding.UTF8);
  Value := TJSONObject.ParseJSONValue(Text);
  try
    if not (Value is TJSONObject) then
      raise Exception.Create('ICOStart 配置文件不是有效 JSON 对象。');
    SchemaValue := TJSONObject(Value).GetValue('schemaVersion');
    if Assigned(SchemaValue) and (StrToIntDef(SchemaValue.Value, 1) > 1) then
      raise EProfileVersionError.Create('配置文件版本高于当前 ICOStart 支持范围（PROFILE-VERSION-001）。请升级 ICOStart 后再打开。');
    Result.FromJson(TJSONObject(Value));
  except
    on E: EProfileVersionError do
    begin
      LogException('PROFILE-VERSION-001', E);
      Result.Free;
      raise;
    end;
    on E: Exception do
    begin
      LogException('PROFILE-LOAD-001', E);
      if TFile.Exists(ProfilePath) then
        MoveFileEx(PChar(ProfilePath), PChar(CorruptProfilePath), MOVEFILE_WRITE_THROUGH);
      Result.Free;
      Result := TProfile.Create;
      Result.EnsureDefaults;
    end;
  end;
  Value.Free;
end;

procedure TProfileStore.Save(const Profile: TProfile);
var
  TempPath, Output: string;
  Root: TJSONObject;
begin
  try
    TDirectory.CreateDirectory(FRoot);
    CreateRestorePoint;
    Root := Profile.ToJson;
    try
      Output := Root.Format(2);
      TempPath := ProfilePath + '.tmp';
      TFile.WriteAllText(TempPath, Output, TEncoding.UTF8);
      if not MoveFileEx(PChar(TempPath), PChar(ProfilePath),
        MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
        RaiseLastOSError;
    finally
      Root.Free;
    end;
  except
    on E: Exception do
    begin
      LogException('PROFILE-SAVE-001', E);
      raise EProfileStoreError.Create('无法保存配置（PROFILE-SAVE-001）。请检查磁盘空间和配置目录权限。');
    end;
  end;
end;

end.
