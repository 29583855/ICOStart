param(
    [ValidateSet('Win64', 'OSXARM64', 'Linux64')]
    [string]$Platform = 'Win64',
    [string]$BdsRoot = 'C:\Program Files (x86)\Embarcadero\Studio\23.0'
)

# 2026-12-06：加载本机 Delphi 环境，记录所选平台的完整样机构建结果。
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$rsvars = Join-Path $BdsRoot 'bin\rsvars.bat'
if (-not (Test-Path -LiteralPath $rsvars)) { throw "Missing Delphi environment: $rsvars" }
$lines = & $env:ComSpec /d /c "call `"$rsvars`" >nul && set"
if ($LASTEXITCODE -ne 0) { throw 'Delphi environment initialization failed.' }
foreach ($line in $lines) {
    $index = $line.IndexOf('=')
    if ($index -gt 0) {
        [Environment]::SetEnvironmentVariable($line.Substring(0, $index), $line.Substring($index + 1), 'Process')
    }
}
$msbuild = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\MSBuild.exe'
$project = Join-Path $projectRoot 'platforms\desktop\ICOStartDesktop.dproj'
$logs = Join-Path $projectRoot 'test-output\desktop-probe'
[IO.Directory]::CreateDirectory($logs) | Out-Null
& $msbuild $project /t:Build /nologo /v:minimal /p:Config=Release "/p:Platform=$Platform" `
    /p:DCC_BuildAllUnits=true | Tee-Object -FilePath (Join-Path $logs "$Platform.txt")
exit $LASTEXITCODE
