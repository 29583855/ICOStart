param(
    [ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.]+)?$')]
    [string]$Version = '0.1.0-preview.20261125',
    [string]$BdsRoot = 'C:\Program Files (x86)\Embarcadero\Studio\23.0'
)

# 2026-11-25：载入 Delphi 环境，以真实 Release 配置编译两个架构并打包运行资源。
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$rsvars = Join-Path $BdsRoot 'bin\rsvars.bat'
if (-not (Test-Path -LiteralPath $rsvars)) {
    throw "Delphi environment script not found: $rsvars"
}
$environmentLines = & $env:ComSpec /d /c "call `"$rsvars`" >nul && set"
if ($LASTEXITCODE -ne 0) { throw 'Loading the Delphi environment failed.' }
foreach ($line in $environmentLines) {
    $separator = $line.IndexOf('=')
    if ($separator -gt 0) {
        [Environment]::SetEnvironmentVariable(
            $line.Substring(0, $separator), $line.Substring($separator + 1), 'Process')
    }
}
$msbuild = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\MSBuild.exe'
$releaseRoot = Join-Path $projectRoot "dist\$Version"
$evidenceRoot = Join-Path $projectRoot "test-output\release-$Version"
[IO.Directory]::CreateDirectory($releaseRoot) | Out-Null
[IO.Directory]::CreateDirectory($evidenceRoot) | Out-Null
$checksums = [Collections.Generic.List[string]]::new()
$utf8 = [Text.UTF8Encoding]::new($false)
Push-Location $projectRoot
try {
    foreach ($architecture in @('Win64', 'Win32')) {
        $buildOutput = @(& $msbuild 'ICOStart.dproj' /t:Build /nologo /v:normal `
            /p:Config=Release "/p:Platform=$architecture" /p:DCC_BuildAllUnits=true 2>&1 |
            ForEach-Object { $_.ToString() })
        $buildExitCode = $LASTEXITCODE
        [IO.File]::WriteAllLines((Join-Path $evidenceRoot "$architecture-build.txt"),
            [string[]]$buildOutput, $utf8)
        if ($buildExitCode -ne 0) {
            throw "$architecture Release build failed. See $evidenceRoot."
        }
        $binary = Join-Path $projectRoot "$architecture\Release\ICOStart.exe"
        if (-not (Test-Path -LiteralPath $binary)) {
            throw "Release executable not found: $binary"
        }
        # 2026-11-25：使用唯一暂存目录，避免上一次打包遗留文件进入新压缩包。
        $staging = Join-Path $projectRoot ('build\packages\' + [Guid]::NewGuid().ToString('N'))
        [IO.Directory]::CreateDirectory($staging) | Out-Null
        Copy-Item -LiteralPath $binary -Destination (Join-Path $staging 'ICOStart.exe')
        Copy-Item -LiteralPath (Join-Path $projectRoot 'resources') -Destination $staging -Recurse
        foreach ($document in @('README.md', 'THIRD-PARTY-NOTICES.md', 'CHANGELOG.md')) {
            Copy-Item -LiteralPath (Join-Path $projectRoot $document) -Destination $staging
        }
        $cpu = 'x64'
        if ($architecture -eq 'Win32') { $cpu = 'x86' }
        $archiveName = "ICOStart-$Version-windows-$cpu.zip"
        $archivePath = Join-Path $releaseRoot $archiveName
        Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $archivePath -Force
        $hash = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
        $checksums.Add("$hash  $archiveName")
        Write-Output "PASS $architecture Release build and package: $archivePath"
    }
    [IO.File]::WriteAllLines((Join-Path $releaseRoot 'SHA256SUMS.txt'), $checksums, $utf8)
}
finally {
    Pop-Location
}
