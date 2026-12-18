param(
    [Parameter(Mandatory)] [string]$CatalogFile,
    [string]$BdsRoot = 'C:\Program Files (x86)\Embarcadero\Studio\23.0'
)

# 2026-12-06：从与现有 Delphi 12.3 匹配的离线介质安装目标，并核对实际编译器。
$ErrorActionPreference = 'Stop'
$catalog = Get-Item -LiteralPath $CatalogFile
if ($catalog.Extension -ne '.gof') { throw 'Expected the .gof file inside the RAD Studio 12.3 image.' }
$tool = Join-Path $BdsRoot 'bin\GetItCmd.exe'
$settings = 'HKCU:\Software\Embarcadero\BDS\23.0\CatalogRepository'
$previous = Get-ItemProperty -LiteralPath $settings
try {
    Set-ItemProperty -LiteralPath $settings -Name ServiceKind -Value 'Offline'
    Set-ItemProperty -LiteralPath $settings -Name ServicePath -Value $catalog.FullName
    $targets = [ordered]@{
        'Delphi_Linux_Enterprise-23.0.55362.2017' = 'dcclinux64.exe'
        'Delphi_macOS_Enterprise-23.0.55362.2017' = 'dccosxarm64.exe'
    }
    $failed = @()
    foreach ($entry in $targets.GetEnumerator()) {
        $compiler = Join-Path $BdsRoot ('bin\' + $entry.Value)
        if (Test-Path -LiteralPath $compiler -PathType Leaf) { continue }
        & $tool "--install=$($entry.Key)" --verb=normal
        if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $compiler -PathType Leaf)) {
            $failed += $entry.Value
        }
    }
    if ($failed.Count) { throw ('Compiler installation incomplete: ' + ($failed -join ', ')) }
} finally {
    Set-ItemProperty -LiteralPath $settings -Name ServicePath -Value $previous.ServicePath
    Set-ItemProperty -LiteralPath $settings -Name ServiceKind -Value $previous.ServiceKind
}
