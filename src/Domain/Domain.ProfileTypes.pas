unit Domain.ProfileTypes;

interface

// 2026-12-06：保持 schema 1 的原始值，渲染、路径解析与热键注册由目标平台处理。
type
  TProfileColor = Integer;
  TProfilePath = string;
  TProfileKeyCode = Cardinal;
  TProfileModifiers = Cardinal;

const
  ProfileBlack = 0;

implementation

end.
