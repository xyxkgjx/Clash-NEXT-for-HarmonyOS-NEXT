param(
    [ValidateSet("arm64", "x86_64", "all")]
    [string]$Arch = "all"
)

$ErrorActionPreference = "Stop"

$RootDir = (Resolve-Path "$PSScriptRoot\..\..").Path
$GoExe = Join-Path $RootDir "tools\go\bin\go.exe"
if (-not (Test-Path $GoExe)) {
    $goCmd = Get-Command go -ErrorAction SilentlyContinue
    if ($null -ne $goCmd) {
        $GoExe = $goCmd.Source
    }
}
$BridgeDir = Join-Path $RootDir "core\ohosbridge"
$ArCmd = Join-Path $RootDir "core\scripts\ar-ohos.cmd"

if (-not $GoExe -or -not (Test-Path $GoExe)) {
    throw "Go executable not found at tools\go\bin\go.exe or in PATH"
}
if (-not (Test-Path $ArCmd)) {
    throw "ar wrapper not found at $ArCmd"
}

function Build-CoreArch {
    param(
        [string]$TargetName,
        [string]$GoArch,
        [string]$AbiDir,
        [string]$ClangScript
    )

    $ClangCmd = Join-Path $RootDir "core\scripts\$ClangScript"
    if (-not (Test-Path $ClangCmd)) {
        throw "Clang wrapper not found at $ClangCmd"
    }

    $OutDir = Join-Path $RootDir "entry\src\main\cpp\prebuilt\$AbiDir"
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

    $env:GOPROXY = "https://goproxy.cn,direct"
    $env:CGO_ENABLED = "1"
    $env:GOOS = "linux"
    $env:GOARCH = $GoArch
    $env:CC = $ClangCmd
    $env:AR = $ArCmd
    $env:CGO_CFLAGS = "-fPIC -O2 -fno-emulated-tls -ftls-model=global-dynamic"
    $env:CGO_LDFLAGS = ""

    Push-Location $BridgeDir
    try {
        Write-Host "Running go mod tidy for $TargetName ($AbiDir)..."
        & $GoExe mod tidy
        if ($LASTEXITCODE -ne 0) {
            throw "go mod tidy failed with exit code $LASTEXITCODE"
        }

        $OutLib = Join-Path $OutDir "libclash.a"
        Write-Host "Building mihomo c-archive ($TargetName / $AbiDir) -> $OutLib ..."
        & $GoExe build -v -trimpath -tags "with_gvisor" -buildmode=c-archive -ldflags="-s -w -checklinkname=0 -extar=$ArCmd" -o $OutLib .
        if ($LASTEXITCODE -ne 0) {
            throw "go build ($AbiDir) failed with exit code $LASTEXITCODE"
        }

        Write-Host "Build succeeded for $AbiDir!"
        Get-ChildItem $OutDir | Format-Table Name, Length -AutoSize
    }
    finally {
        Pop-Location
    }
}

if ($Arch -eq "arm64" -or $Arch -eq "all") {
    Build-CoreArch -TargetName "aarch64-linux-ohos" -GoArch "arm64" -AbiDir "arm64-v8a" -ClangScript "clang-ohos-arm64.cmd"
}
if ($Arch -eq "x86_64" -or $Arch -eq "all") {
    Build-CoreArch -TargetName "x86_64-linux-ohos" -GoArch "amd64" -AbiDir "x86_64" -ClangScript "clang-ohos-x86_64.cmd"
}
