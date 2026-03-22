$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ProjectRoot

cmd /c "`"$vsDevCmd`" -arch=x64 -host_arch=x64 && set" |
ForEach-Object {
    if ($_ -match "^(.*?)=(.*)$") {
        Set-Item -Path "env:$($matches[1])" -Value $matches[2]
    }
}

# 只影响当前脚本进程
$env:WindowsSdkDir = "C:\Program Files (x86)\Windows Kits\10\"
$env:WindowsSDKVersion = "10.0.22621.0\"

if (Test-Path ".zig-cache") {
    Remove-Item ".zig-cache" -Recurse -Force
}
if (Test-Path "zig-out\sdl-vendor") {
    Remove-Item "zig-out\sdl-vendor" -Recurse -Force
}

Write-Host "VSCMD_VER=$env:VSCMD_VER"
Write-Host "WindowsSdkDir=$env:WindowsSdkDir"
Write-Host "WindowsSDKVersion=$env:WindowsSDKVersion"

$env:CC  = "clang"
$env:CXX = "clang++"

zig build -Dtarget=x86_64-windows-gnu -Dvulkan=true @args

.\zig-out\bin\FN_Simulation.exe @args
Write-Output $LASTEXITCODE @args