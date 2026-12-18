unit Services.DesktopBinding;

interface

uses
  Domain.Model;

type
  TDesktopBinding = record
    Target: string;
    Arguments: string;
    WorkingDirectory: string;
  end;

function DesktopKey: string;
function ReadDesktopBinding(const Item: TLaunchItem; const Platform: string): TDesktopBinding;
procedure WriteDesktopBinding(const Item: TLaunchItem; const Platform: string;
  const Binding: TDesktopBinding);

implementation

uses
  System.SysUtils, System.JSON;

const
  BindingKey = 'icostartDesktopBindings';

// 2026-12-06：使用固定标识保存平台路径，避免受本机语言与 CPU 架构影响。
function DesktopKey: string;
begin
  {$IF Defined(MSWINDOWS)}
  Result := 'windows';
  {$ELSEIF Defined(MACOS)}
  Result := 'macos';
  {$ELSEIF Defined(LINUX)}
  Result := 'linux';
  {$ELSE}
  raise ENotSupportedException.Create('此平台尚未配置路径绑定');
  {$ENDIF}
end;

// 2026-12-06：查找本机绑定，未绑定的项目显示备份中的原始启动参数。
function ReadDesktopBinding(const Item: TLaunchItem; const Platform: string): TDesktopBinding;
var
  All, Entry: TJSONObject;
begin
  Result.Target := Item.Target;
  Result.Arguments := Item.Arguments;
  Result.WorkingDirectory := Item.WorkingDirectory;
  All := Item.LegacyMetadata.GetValue<TJSONObject>(BindingKey, nil);
  if All = nil then Exit;
  Entry := All.GetValue<TJSONObject>(Platform, nil);
  if Entry = nil then Exit;
  Result.Target := Entry.GetValue<string>('target', Result.Target);
  Result.Arguments := Entry.GetValue<string>('arguments', Result.Arguments);
  Result.WorkingDirectory := Entry.GetValue<string>('workingDirectory', Result.WorkingDirectory);
end;

// 2026-12-06：利用旧版也会克隆的扩展对象保存本机绑定，保留所有其他平台记录。
procedure WriteDesktopBinding(const Item: TLaunchItem; const Platform: string;
  const Binding: TDesktopBinding);
var
  All, Entry: TJSONObject;
begin
  if (Platform <> 'linux') and (Platform <> 'macos') and (Platform <> 'windows') then
    raise EArgumentException.CreateFmt('未知的桌面系统 %s', [Platform]);
  if Trim(Binding.Target) = '' then raise EArgumentException.Create('启动位置不能为空');
  All := Item.LegacyMetadata.GetValue<TJSONObject>(BindingKey, nil);
  if All = nil then
  begin
    if Item.LegacyMetadata.GetValue(BindingKey) <> nil then
      raise EConvertError.Create('已有平台绑定格式无法读取');
    All := TJSONObject.Create;
    Item.LegacyMetadata.AddPair(BindingKey, All);
  end;
  Entry := TJSONObject.Create;
  Entry.AddPair('target', Binding.Target);
  Entry.AddPair('arguments', Binding.Arguments);
  Entry.AddPair('workingDirectory', Binding.WorkingDirectory);
  All.RemovePair(Platform).Free;
  All.AddPair(Platform, Entry);
end;

end.
