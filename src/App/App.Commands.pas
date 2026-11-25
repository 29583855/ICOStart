unit App.Commands;

interface

type
  TAppCommand = (acSeparator, acSettings, acCheckUpdate, acFeedback, acHomepage,
    acAbout, acExit, acAddFile, acAddUrl, acAddSystem, acCreateFolder,
    acImportShortcut, acLogoff, acHibernate, acRestart, acShutdown);

const
  SettingsCommands: array[0..8] of TAppCommand = (acSettings, acSeparator,
    acCheckUpdate, acFeedback, acHomepage, acSeparator, acAbout, acSeparator, acExit);
  AddCommands: array[0..5] of TAppCommand = (acAddFile, acAddUrl, acAddSystem,
    acSeparator, acCreateFolder, acImportShortcut);
  PowerCommands: array[0..3] of TAppCommand = (acLogoff, acHibernate, acRestart, acShutdown);

function AppCommandCaption(const Command: TAppCommand): string;

implementation

// 2026-11-14：显示文字只用于绘制，事件分派使用命令枚举，分隔线不占业务编号。
function AppCommandCaption(const Command: TAppCommand): string;
const
  Captions: array[TAppCommand] of string = ('-', '设置', '检查更新', '建议提交',
    '访问主页', '关于', '退出', '添加文件', '添加网址', '添加系统功能',
    '创建文件夹', '导入快捷方式', '注销', '休眠', '重启', '关机');
begin
  Result := Captions[Command];
end;

end.
