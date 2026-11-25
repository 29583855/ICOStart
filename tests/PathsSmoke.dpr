program PathsSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils,
  Infrastructure.Paths in 'src\Infrastructure\Infrastructure.Paths.pas';

procedure ExpectPathError(const Root, Relative: string);
var
  Raised: Boolean;
begin
  Raised := False;
  try
    ResolveRelativePath(Root, Relative);
  except
    on E: EPathSafetyError do Raised := True;
  end;
  if not Raised then
    raise Exception.Create('Expected path safety rejection.');
end;

var
  Root, MovedRoot, FullPath, LongRoot, Segment: string;
  Index: Integer;
begin
  Root := TPath.Combine(TPath.GetTempPath, 'ICOStart-PathsSmoke');
  FullPath := ResolveRelativePath(Root, 'App\Tool.exe');
  if not SameText(FullPath, TPath.Combine(Root, 'App\Tool.exe')) then
    raise Exception.Create('Relative path resolution failed.');
  if not SameText(MakeRelativePath(Root, FullPath), 'App\Tool.exe') then
    raise Exception.Create('Absolute path conversion failed.');
  ExpectPathError(Root, '..\outside.txt');
  ExpectPathError(Root, 'C:\Windows\notepad.exe');
  MovedRoot := TPath.Combine(TPath.GetTempPath, 'ICOStart-PathsSmoke-Moved');
  if not SameText(ResolveRelativePath(MovedRoot, MakeRelativePath(Root, FullPath)),
    TPath.Combine(MovedRoot, 'App\Tool.exe')) then
    raise Exception.Create('Moved root did not rebase the relative path.');
  if NormalizeRootPath(TPath.Combine(TPath.GetTempPath, 'ICOStart-Missing-Root')) = '' then
    raise Exception.Create('Missing root should still normalize as an absolute path.');
  LongRoot := TPath.Combine(TPath.GetTempPath, 'ICOStart-LongPath');
  Segment := StringOfChar('a', 30);
  for Index := 1 to 10 do LongRoot := TPath.Combine(LongRoot, Segment);
  FullPath := ResolveRelativePath(LongRoot, 'App\Tool.exe');
  if not SameText(MakeRelativePath(LongRoot, FullPath), 'App\Tool.exe') then
    raise Exception.Create('Long path round trip failed.');
  Writeln('Paths smoke test passed.');
end.
