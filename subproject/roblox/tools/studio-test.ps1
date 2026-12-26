#Requires -Version 7.0
# Starts an isolated local test. Does not publish, replace or save a Roblox experience.
[CmdletBinding()]
param([switch] $Quick)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Push-Location -LiteralPath (Join-Path $PSScriptRoot '..')
try {
    $studio = Get-ChildItem -Path "$env:LOCALAPPDATA\Roblox\Versions\*\RobloxStudioBeta.exe" -File |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (!$studio) { throw 'Install Roblox Studio first.' }
    $variant = if ($Quick) { 'test' } else { 'full' }
    $tag = 'PlayTest-' + (Get-Date -Format 'yyyyMMdd-HHmmssfff')
    $file = ".work/$tag.rbxl"
    & ./.work/bin/lune.exe run tools/build $file $variant
    if ($LASTEXITCODE -ne 0) { throw 'Cannot build the test place. Run tools/build.ps1 first.' }
    $scriptPath = (Get-Item -LiteralPath 'tests/play.luau').FullName
    $placePath = (Get-Item -LiteralPath $file).FullName
    $argsLine = "--task RunScript --runScriptFile `"$scriptPath`" --localPlaceFile `"$placePath`" --quitAfterExecution"
    $start = Get-Date
    $job = Start-Process -FilePath $studio.FullName -ArgumentList $argsLine -WindowStyle Hidden -PassThru
    if (!$job.WaitForExit(480000)) {
        throw "Studio did not finish in 8 min. Check the test instance with process ID $($job.Id)."
    }
    $logs = Get-ChildItem -Path "$env:LOCALAPPDATA\Roblox\logs" -Filter '*Studio_*' -File |
        Where-Object { $_.CreationTime -ge $start } | Sort-Object CreationTime
    $output = @(foreach ($log in $logs) {
        Get-Content -LiteralPath $log.FullName | Where-Object { $_ -match '\[FLog::CreatorOutput\] PORT_' }
    })
    $output | Set-Content -LiteralPath ".work/$tag.log" -Encoding utf8
    $output | Write-Host
    if ($job.ExitCode -ne 0 -or !($output -match 'PORT_REPORT true') -or !($output -match 'PORT_PLAY true')) {
        throw "Studio run failed ($($job.ExitCode)). See .work/$tag.log"
    }
    if (!$Quick -and @($output -match 'PORT_FINISH \w+ true').Count -ne 8) {
        throw 'Incomplete drive in Studio.'
    }
} finally {
    Pop-Location
}
