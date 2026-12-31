param(
    [string]$BdsRoot = 'C:\Program Files (x86)\Embarcadero\Studio\23.0'
)

# 2026-11-25：以发布优化选项运行已有相关回归，测试输出与运行包分别存放。
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$tests = @('CategoryMenuSmoke', 'CategoryIconsSmoke', 'EdgeAutoHideSmoke', 'WindowMoveSmoke',
    'ItemTreeSmoke', 'FunctionalSmoke', 'BackupAssetsSmoke', 'DomainSmoke',
    'BackupSmoke', 'ProfileStoreSmoke', 'SystemActionsSmoke', 'SystemLinksSmoke',
    'PathsSmoke', 'CngCryptoSmoke', 'PortableCoreSmoke', 'RestorePointSmoke')
$evidenceRoot = Join-Path $projectRoot 'test-output\release-20261125'
[IO.Directory]::CreateDirectory($evidenceRoot) | Out-Null
$utf8 = [Text.UTF8Encoding]::new($false)
Push-Location $projectRoot
try {
    foreach ($architecture in @('Win64', 'Win32')) {
        $compiler = Join-Path $BdsRoot 'bin64\dcc64.exe'
        if ($architecture -eq 'Win32') { $compiler = Join-Path $BdsRoot 'bin\dcc32.exe' }
        $outputPath = Join-Path $projectRoot "build\release-tests\$architecture"
        [IO.Directory]::CreateDirectory($outputPath) | Out-Null
        $transcript = [Collections.Generic.List[string]]::new()
        try {
            foreach ($test in $tests) {
                $transcript.Add("TEST $architecture $test")
                $buildOutput = @(& $compiler -B -CC '-$D-' '-$L-' '-$O+' `
                    "-E$outputPath" "-N0$outputPath" `
                    '-Usrc\App;src\Domain;src\Services;src\Windowing;src\Infrastructure;src\Integration' `
                    "tests\$test.dpr" 2>&1 | ForEach-Object { $_.ToString() })
                $buildExitCode = $LASTEXITCODE
                $transcript.AddRange([string[]]$buildOutput)
                if ($buildExitCode -ne 0) { throw "$architecture $test compilation failed." }
                $stdoutPath = Join-Path $evidenceRoot "$architecture-$test.stdout.txt"
                $stderrPath = Join-Path $evidenceRoot "$architecture-$test.stderr.txt"
                $process = Start-Process -FilePath (Join-Path $outputPath "$test.exe") `
                    -WorkingDirectory $projectRoot -WindowStyle Hidden -PassThru `
                    -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
                if (-not $process.WaitForExit(60000)) {
                    $process.Kill()
                    throw "$architecture $test exceeded 60 seconds."
                }
                $process.WaitForExit()
                $testOutput = [IO.File]::ReadAllText($stdoutPath)
                $transcript.Add($testOutput)
                $transcript.Add([IO.File]::ReadAllText($stderrPath))
                if (($process.ExitCode -ne 0) -or ($testOutput -notmatch '(?i)pass')) {
                    throw "$architecture $test failed. See $evidenceRoot."
                }
                Write-Output "PASS $architecture $test"
            }
        }
        finally {
            [IO.File]::WriteAllLines((Join-Path $evidenceRoot "$architecture-regression.txt"),
                $transcript, $utf8)
        }
    }
}
finally {
    Pop-Location
}
