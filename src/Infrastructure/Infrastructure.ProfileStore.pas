unit Infrastructure.ProfileStore;

interface

uses
  System.SysUtils, System.IOUtils, System.JSON,
  System.Generics.Defaults, System.Generics.Collections, Domain.Model,
  Infrastructure.Logging;

type
  EProfileStoreError = class(Exception);
  EProfileVersionError = class(EProfileStoreError);

  TProfileStore = class
  private
    FRoot: string;
    FAssetRoot: string;
    function ProfilePath: string;
    function CorruptProfilePath: string;
    function BackupDirectory: string;
  public
    constructor Create(const RootOverride: string = '');
    function Load: TProfile;
    procedure Save(const Profile: TProfile);
    procedure CreateRestorePoint;
    property Root: string read FRoot;
    property AssetRoot: string read FAssetRoot;
  end;

implementation

uses Infrastructure.PlatformFiles;

// 2026-12-06：指定根目录时配置与资源均留在该目录，默认按桌面规范存储。
constructor TProfileStore.Create(const RootOverride: string);
begin
  inherited Create;
  if RootOverride <> '' then
  begin
    FRoot := RootOverride;
    FAssetRoot := TPath.Combine(FRoot, 'assets');
  end
  else
  begin
    FRoot := DefaultProfileDirectory;
    FAssetRoot := DefaultAssetDirectory;
  end;
end;

function TProfileStore.ProfilePath: string;
begin
  Result := TPath.Combine(FRoot, 'profile.json');
end;

function TProfileStore.CorruptProfilePath: string;
begin
  Result := TPath.Combine(FRoot, 'profile.corrupt.' +
    FormatDateTime('yyyymmdd-hhnnss', Now) + '-' + TGUID.NewGuid.ToString + '.json');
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
    'profile-' + FormatDateTime('yyyymmdd-hhnnss-zzz', Now) + '-' + TGUID.NewGuid.ToString + '.json');
  TFile.Copy(ProfilePath, Destination, False);
  Files := TDirectory.GetFiles(BackupDirectory, 'profile-*.json');
  TArray.Sort<string>(Files, TComparer<string>.Default);
  for Index := 0 to Length(Files) - 21 do
    TFile.Delete(Files[Index]);
end;

// 2026-12-06：读取失败不覆盖磁盘文件，先保留损坏样本再返回默认面板。
function TProfileStore.Load: TProfile;
var
  Text: string;
  Value: TJSONValue;
  SchemaValue: TJSONValue;
begin
  Result := TProfile.Create;
  try
    if not TFile.Exists(ProfilePath) then
    begin
      Result.EnsureDefaults;
      Exit;
    end;
    Text := TFile.ReadAllText(ProfilePath, TEncoding.UTF8);
    Value := TJSONObject.ParseJSONValue(Text);
    try
      try
        if not (Value is TJSONObject) then
          raise Exception.Create('ICOStart 配置文件不是有效 JSON 对象。');
        SchemaValue := TJSONObject(Value).GetValue('schemaVersion');
        if Assigned(SchemaValue) and (StrToIntDef(SchemaValue.Value, 1) > 1) then
          raise EProfileVersionError.Create('配置版本过高（PROFILE-VERSION-001），请升级 ICOStart。');
        Result.FromJson(TJSONObject(Value));
      except
        on E: EProfileVersionError do
        begin
          LogException('PROFILE-VERSION-001', E);
          raise;
        end;
        on E: Exception do
        begin
          LogException('PROFILE-LOAD-001', E);
          TFile.Move(ProfilePath, CorruptProfilePath);
          FreeAndNil(Result);
          Result := TProfile.Create;
          Result.EnsureDefaults;
        end;
      end;
    finally
      Value.Free;
    end;
  except
    Result.Free;
    raise;
  end;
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
      TempPath := ProfilePath + '.' + TGUID.NewGuid.ToString + '.tmp';
      try
        TFile.WriteAllText(TempPath, Output, TEncoding.UTF8);
        CommitSiblingFile(TempPath, ProfilePath);
      finally
        if TFile.Exists(TempPath) then TFile.Delete(TempPath);
      end;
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
