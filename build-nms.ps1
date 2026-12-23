# Buduje NMS - Pomoc (Windows x64). Wynik: dist\
# Narzedzia (Flutter 3.24.5, vcpkg, venv Pythona) sa w $Tools, obok systemowych wersji.
param(
    [string]$Tools = "$env:USERPROFILE\nms-build-tools",
    [string]$VisualStudio = "C:\Program Files\Microsoft Visual Studio\2022\Community",
    [switch]$SkipCargo
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Invoke-Step([string]$Name, [scriptblock]$Command) {
    Write-Host "== $Name"
    & $Command
    if ($LASTEXITCODE -ne 0) { throw "$Name - kod bledu $LASTEXITCODE" }
}

# Srodowisko kompilatora VS 2022
cmd /c "`"$VisualStudio\VC\Auxiliary\Build\vcvars64.bat`" >nul && set" | ForEach-Object {
    if ($_ -match '^([^=]+)=(.*)$') { Set-Item -LiteralPath "env:$($Matches[1])" -Value $Matches[2] }
}
$env:VCPKG_ROOT = "$Tools\vcpkg"
$env:RUSTUP_TOOLCHAIN = '1.75-x86_64-pc-windows-msvc'
$env:Path = "$Tools\flutter-3.24.5\bin;$Tools\venv\Scripts;$env:Path"
$python = "$Tools\venv\Scripts\python.exe"
$release = 'flutter\build\windows\x64\runner\Release'

if (-not $SkipCargo) {
    $features = & $python build.py --portable --flutter --hwcodec --vram --print-features
    if ($LASTEXITCODE -ne 0) { throw 'build.py --print-features' }
    Invoke-Step 'Rust' { cargo build --locked --features $features --lib --release }
}
Invoke-Step 'Wirtualny ekran' { cargo build --locked --release -p dylib_virtual_display }
Push-Location flutter
try { Invoke-Step 'Flutter' { flutter build windows --release } } finally { Pop-Location }

Copy-Item target\release\dylib_virtual_display.dll $release -Force
Copy-Item LICENCE, NOTICE-NMS.md $release -Force

Push-Location libs\portable
try {
    Invoke-Step 'Pakowanie do jednego pliku' {
        & $python generate.py -f "..\..\$release" -o . -e "..\..\$release\NMS-Pomoc.exe"
    }
} finally { Pop-Location }

New-Item -ItemType Directory -Force dist | Out-Null
$packer = 'target\release\rustdesk-portable-packer.exe'
Copy-Item $packer dist\NMS-Pomoc.exe -Force
# Koncowka "install.exe" sprawia, ze program od razu otwiera okno instalacji.
Copy-Item $packer dist\NMS-Pomoc-install.exe -Force
Get-ChildItem dist | Select-Object Name, Length
