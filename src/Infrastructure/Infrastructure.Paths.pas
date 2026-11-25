unit Infrastructure.Paths;

interface

uses
  System.SysUtils;

type
  EPathSafetyError = class(Exception);

function NormalizeRootPath(const RootPath: string): string;
function ResolveRelativePath(const RootPath, RelativePath: string): string;
function MakeRelativePath(const RootPath, AbsolutePath: string): string;

implementation

uses
  System.IOUtils, System.StrUtils;

function NormalizeRootPath(const RootPath: string): string;
begin
  if Trim(RootPath) = '' then
    raise EPathSafetyError.Create('路径根目录不能为空（PATH-ROOT-001）。');
  Result := ExcludeTrailingPathDelimiter(ExpandFileName(RootPath));
  if not TPath.IsPathRooted(Result) then
    raise EPathSafetyError.Create('路径根目录必须是绝对路径（PATH-ROOT-002）。');
end;

function IsInsideRoot(const RootPath, Candidate: string): Boolean;
var
  RootWithDelimiter: string;
begin
  RootWithDelimiter := IncludeTrailingPathDelimiter(RootPath);
  Result := SameText(Candidate, RootPath) or
    StartsText(RootWithDelimiter, Candidate);
end;

function ResolveRelativePath(const RootPath, RelativePath: string): string;
var
  Root, Candidate: string;
begin
  Root := NormalizeRootPath(RootPath);
  if Trim(RelativePath) = '' then
    raise EPathSafetyError.Create('相对路径不能为空（PATH-REL-001）。');
  if TPath.IsPathRooted(RelativePath) then
    raise EPathSafetyError.Create('相对路径不能是绝对路径（PATH-REL-002）。');
  Candidate := ExpandFileName(TPath.Combine(Root, RelativePath));
  if not IsInsideRoot(Root, Candidate) then
    raise EPathSafetyError.Create('相对路径越出了根目录（PATH-REL-003）。');
  Result := Candidate;
end;

function MakeRelativePath(const RootPath, AbsolutePath: string): string;
var
  Root, Candidate: string;
begin
  Root := NormalizeRootPath(RootPath);
  if not TPath.IsPathRooted(AbsolutePath) then
    raise EPathSafetyError.Create('目标路径必须是绝对路径（PATH-ABS-001）。');
  Candidate := ExpandFileName(AbsolutePath);
  if not IsInsideRoot(Root, Candidate) then
    raise EPathSafetyError.Create('目标路径不在根目录内（PATH-ABS-002）。');
  Result := Copy(Candidate, Length(IncludeTrailingPathDelimiter(Root)) + 1, MaxInt);
end;

end.
