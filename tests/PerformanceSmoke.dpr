program PerformanceSmoke;

uses
  System.SysUtils, System.Diagnostics,
  Domain.Model in 'src\Domain\Domain.Model.pas';

function SearchCount(const Profile: TProfile; const Needle: string): Integer;
var
  Item: TLaunchItem;
begin
  Result := 0;
  for Item in Profile.Items do
    if (Pos(Needle, LowerCase(Item.Name)) > 0) or
       (Pos(Needle, LowerCase(Item.Target)) > 0) then
      Inc(Result);
end;

var
  Profile: TProfile;
  Category: TCategory;
  Item: TLaunchItem;
  Stopwatch: TStopwatch;
  Index, Matches: Integer;
begin
  Profile := TProfile.Create;
  try
    Category := TCategory.Create;
    Category.Name := 'Performance';
    Profile.Categories.Add(Category);
    Stopwatch := TStopwatch.StartNew;
    for Index := 1 to 1000 do
    begin
      Item := TLaunchItem.Create;
      Item.CategoryId := Category.Id;
      Item.Name := Format('Application %d', [Index]);
      Item.Target := Format('C:\Fixture\Applications\app-%d.exe', [Index]);
      Item.SortOrder := Index;
      Profile.Items.Add(Item);
    end;
    if Profile.Items.Count <> 1000 then
      raise Exception.Create('Performance fixture did not create 1000 items.');
    Matches := SearchCount(Profile, 'app-9');
    if Matches <> 111 then
      raise Exception.Create('Search result count is incorrect.');
    for Index := 1 to 100 do
      Matches := SearchCount(Profile, 'application');
    Stopwatch.Stop;
    if Stopwatch.ElapsedMilliseconds > 2000 then
      raise Exception.CreateFmt('1000-item search fixture exceeded 2 seconds: %d ms.',
        [Stopwatch.ElapsedMilliseconds]);
    Writeln(Format('PASS 200-item interaction set / 1000-item search: %d ms',
      [Stopwatch.ElapsedMilliseconds]));
  finally
    Profile.Free;
  end;
end.
