#Requires -Version 7.0
# No build step is needed to play or edit the checked-in place.
[CmdletBinding()]
param(
    [switch] $UseCache,
    [switch] $Check,
    [switch] $Studio,
    [switch] $Release
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Invoke-LocalBuildTool {
    param([string] $Command, [string[]] $Arguments)
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Command $Arguments exited with $LASTEXITCODE" }
}

function Export-GameRoads {
    $engine = (Get-Item -LiteralPath '.work/bin/Godot_v4.6.1-stable_win64_console.exe').FullName
    if (!(Test-Path -LiteralPath '../../.godot/imported') -or
        !(Get-ChildItem -Path '../../.godot/imported/Pretendard-Bold.woff2-*.fontdata' -ErrorAction SilentlyContinue)) {
        Invoke-LocalBuildTool $engine @('--headless', '--path', '../..', '--import')
    }
    # Using the dummy renderer would lose the transforms in the MultiMeshes.
    $arguments = '--path ../.. --rendering-driver opengl3 --disable-render-loop --audio-driver Dummy --resolution 64x64 --position -10000,-10000 --script res://subproject/roblox/tools/export.gd'
    $job = Start-Process -FilePath $engine -ArgumentList $arguments -WindowStyle Hidden -PassThru -Wait `
        -RedirectStandardOutput '.work/export.log' -RedirectStandardError '.work/export.err'
    $lines = @(Get-Content -LiteralPath '.work/export.log' | Where-Object { $_ -match '^EXPORTED ' })
    $lines | Write-Host
    # Godot can retain the original art.gd font and shader during engine
    # shutdown. Keep the diagnostics on disk and reject other errors.
    $log = @(Get-Content -LiteralPath '.work/export.err')
    $errors = @($log | Where-Object {
        $_ -match 'ERROR:|SCRIPT ERROR|Parse Error|Failed to load|Invalid call|Invalid access|Assertion failed' -and
        $_ -notmatch '^ERROR: (\d+ shaders of type SceneShaderGLES3 were never freed|\d+ RID allocations of type .+ were leaked at exit\.|\d+ resources still in use at exit .*)$'
    })
    if ($log -match 'resources still in use at exit') {
        Write-Warning 'Godot reported resources at shutdown. Review .work/export.err for details.'
    }
    if ($job.ExitCode -ne 0 -or $lines.Count -ne 8 -or $errors.Count -gt 0) {
        $errors | Write-Host
        throw 'Godot export failed. See .work/export.log and .work/export.err.'
    }
    Invoke-LocalBuildTool 'python' @('-B', 'tools/geometry.py')
}

Push-Location -LiteralPath (Join-Path $PSScriptRoot '..')
try {
    if (!(Test-Path -LiteralPath '.work/bin/lune.exe') -or
        !(Test-Path -LiteralPath '.work/bin/luau-compile.exe') -or
        !(Test-Path -LiteralPath '.work/bin/Godot_v4.6.1-stable_win64_console.exe')) {
        & ./tools/setup.ps1
    }
    $files = @(Get-ChildItem -Path 'src/*.luau','tests/*.luau','tools/*.luau' -File | Select-Object -ExpandProperty FullName)
    Invoke-LocalBuildTool '.work/bin/luau-compile.exe' (@('--null') + $files)
    if (!$UseCache) { Export-GameRoads }
    $lune = '.work/bin/lune.exe'
    if ($Check) {
        foreach ($test in @('regression', 'guidance', 'restart', 'hybrid', 'prompts', 'bus', 'short', 'drive')) {
            Invoke-LocalBuildTool $lune @('run', "tests/$test")
        }
        foreach ($map in @('Station','Home')) {
            Invoke-LocalBuildTool $lune @('run', 'tests/drive', $map, 'free', '1')
        }
    }
    $out = '.work/Rebuilt.rbxl'
    Invoke-LocalBuildTool $lune @('run','tools/build',$out)
    Invoke-LocalBuildTool $lune @('run','tests/place',$out)
    if ($Studio) {
        & ./tools/studio-test.ps1
    }
    if ($Release) {
        $releasePath = 'AccidentBefree.rbxl'
        if (Test-Path -LiteralPath "$releasePath.lock") { throw 'Close the release in Studio first.' }
        if (Test-Path -LiteralPath $releasePath) {
            $backup = '.work/BeforeBuild-' + (Get-Date -Format 'yyyyMMdd-HHmmssfff') + '.rbxl'
            Copy-Item -LiteralPath $releasePath -Destination $backup
            Write-Host "Old local file copied to $backup"
        }
        Copy-Item -LiteralPath $out -Destination $releasePath -Force
        $out = $releasePath
    }
    Write-Host ('Studio place ready at ' + (Get-Item -LiteralPath $out).FullName)
} finally {
    Pop-Location
}
