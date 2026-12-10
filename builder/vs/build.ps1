# Visual Studio's build of longshot-builder (builder/LongshotBuilder.sln calls this for Build, Rebuild and Clean).
# The same steps as `mise run shaders` and `dev.py cargo -- build --release -p longshot-builder`, without mise:
#   1. the Rust target the Windows build uses (x86_64-pc-windows-gnullvm), added to rustup once
#   2. tools.lock's build tools (llvm-mingw, glslang, shaderc), installed once by dev.py into the PC's tools-store
#   3. Longshot's shaders compiled into gen/shaders (the builder refuses a tree without them)
#   4. longshot-builder itself, into target\x86_64-pc-windows-gnullvm\release\longshot-builder.exe
# Needs: Rust (rustup.rs), Python 3 (python.org) and Visual Studio's "Desktop development with C++".
param([ValidateSet('build', 'rebuild', 'clean')][string]$Action = 'build')

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Set-Location $root
$env:CARGO_TARGET_DIR = Join-Path $root 'target'
$env:CARGO_TERM_COLOR = 'never'
$target = 'x86_64-pc-windows-gnullvm'
$exe = Join-Path $root "target\$target\release\longshot-builder.exe"

function Fail([string]$msg) {
    # (this shape lands in Visual Studio's Error List)
    Write-Host "build.ps1 : error : $msg"
    exit 1
}

function Step([string]$what, [string]$cmd, [string[]]$cmdArgs) {
    Write-Host ""
    Write-Host "== $what"
    Write-Host "> $cmd $($cmdArgs -join ' ')"
    & $cmd @cmdArgs
    if ($LASTEXITCODE -ne 0) { Fail "$what failed (exit $LASTEXITCODE)" }
}

foreach ($tool in 'cargo', 'rustup', 'python') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        Fail "'$tool' is not on the PATH: install Rust from https://rustup.rs and Python 3 from python.org, then restart Visual Studio"
    }
}

if ($Action -eq 'clean' -or $Action -eq 'rebuild') {
    Step 'Clean longshot-builder' 'cargo' @('clean', '--release', '--target', $target, '-p', 'longshot-builder')
    if ($Action -eq 'clean') { exit 0 }
}

if (-not ((& rustup target list --installed) -contains $target)) {
    Step "Add the Rust target $target" 'rustup' @('target', 'add', $target)
}

# tools.lock's tools, installed once into the PC's tools-store, linked into this checkout where gen-shaders and
# `longshot-builder --root` look for them: toolchain\, .tools\ and tools\<name>. (dev.py tools links tools\ as a whole,
# but here tools\ is a folder of its own, with Hookshot's dump scripts and blender\, so each tool is linked inside it.)
Step 'Install the build tools' 'python' @('-I', 'scripts/dev.py', 'tools')
# (dev.py tools has linked toolchain\ and .tools\ to the store: the store is the folder toolchain\ names)
$chain = Get-Item (Join-Path $root 'toolchain') -ErrorAction SilentlyContinue
$store = if ($chain -and $chain.Target) { Split-Path ([string]@($chain.Target)[0]) } else { $null }
if (-not $store -or -not (Test-Path (Join-Path $store 'tools'))) { Fail "toolchain\ is not linked to the PC's tools-store after dev.py tools" }
$tools = Join-Path $root 'tools'
if (-not (Test-Path $tools)) { New-Item -ItemType Directory -Path $tools | Out-Null }
foreach ($dir in Get-ChildItem -Directory (Join-Path $store 'tools')) {
    $link = Join-Path $tools $dir.Name
    if (-not (Test-Path $link)) {
        New-Item -ItemType Junction -Path $link -Target $dir.FullName | Out-Null
        Write-Host "linked $link -> $($dir.FullName)"
    }
}

# (dev.py cargo sets the llvm-mingw environment for the target)
Step 'Compile the shaders (gen/shaders)' 'python' @('-I', 'scripts/dev.py', 'cargo', '--', 'run', '-q', '--locked', '-p', 'gen-shaders', '--', 'all', '--pinned')
Step 'Build longshot-builder' 'python' @('-I', 'scripts/dev.py', 'cargo', '--', 'build', '--release', '--locked', '-p', 'longshot-builder')

if (-not (Test-Path $exe)) { Fail "the build finished but $exe is not there" }
Write-Host ""
Write-Host "Built $exe"
