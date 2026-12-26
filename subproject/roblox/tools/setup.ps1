# Build dependencies only. The finished place opens in Studio without any of these.
$ErrorActionPreference = 'Stop'
$dir = Join-Path $PSScriptRoot '../.work/bin'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
function Install-BuildArchive([string] $owner, [string] $version, [string] $name, [string] $sha256) {
    $zip = Join-Path $dir "$name.zip"
    if (!(Test-Path -LiteralPath $zip) -or (Get-FileHash -LiteralPath $zip).Hash -ne $sha256) {
        Write-Host "Downloading $name"
        Invoke-WebRequest -Uri "https://github.com/$owner/releases/download/$version/$name.zip" -OutFile $zip
    }
    if ((Get-FileHash -LiteralPath $zip).Hash -ne $sha256) { throw "Download did not match the release digest for $name" }
    Expand-Archive -LiteralPath $zip -DestinationPath $dir -Force
}
Install-BuildArchive lune-org/lune v0.11.2 lune-0.11.2-windows-x86_64 6d57c0becb358e5865abc60a5b8c442f4a48e3882439c6e7c39f24216b623790
Install-BuildArchive luau-lang/luau 0.751 luau-windows 07381c4c45006cbf4e26082729163ad89a7dea41430430c5dbb1322ab99e1752
Install-BuildArchive JohnnyMorganz/StyLua v2.7.0 stylua-windows-x86_64 137708771affeb81cafae6f16fdc34c8c180a9948f7fb1782379bc46edc43c50
Install-BuildArchive godotengine/godot 4.6.1-stable Godot_v4.6.1-stable_win64.exe 088da0457e2d1f7f8a45e6d4605a42b756ea33b9ccd75059bdbc01bb31c2b40d
