# Builds the Windows release: the Rust core, the Flutter app (trusting only the project's release keys,
# bundling the signed pack) and the Inno Setup installer. Run on Windows with Rust, Flutter, Visual
# Studio (Desktop C++) and Inno Setup 6 (iscc) installed.
#
#   scripts\release-windows.ps1 -Pack <pack-dir>
#
# <pack-dir> holds base.db.zst, manifest.json and manifest.sig, signed with a release key. Output goes to
# out\release\Muslimn-<version>-windows-x64.exe (+ .zip of the portable folder, SHA256SUMS-windows.txt).
param([Parameter(Mandatory = $true)][string]$Pack)
$ErrorActionPreference = 'Stop'

$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$app = Join-Path $root 'app'
$out = Join-Path $root 'out\release'
$packs = Join-Path $app 'assets\packs'
$Pack = Resolve-Path $Pack
foreach ($f in 'base.db.zst', 'manifest.json', 'manifest.sig') {
  if (-not (Test-Path (Join-Path $Pack $f))) { throw "missing $Pack\$f" }
}

$keys = (Get-Content (Join-Path $root 'core\muslimn-pack\release_keys.json') -Raw | ConvertFrom-Json).keys.public -join ','
$pub = Get-Content (Join-Path $app 'pubspec.yaml') -Raw
if ($pub -notmatch '(?m)^version:\s*([0-9.]+)\+([0-9]+)\s*$') { throw 'no version in pubspec.yaml' }
$version = $Matches[1]; $build = $Matches[2]
Write-Host "version $version ($build)"

New-Item -ItemType Directory -Force $out | Out-Null
$backup = Join-Path ([IO.Path]::GetTempPath()) ("muslimn-packs-" + [guid]::NewGuid())
New-Item -ItemType Directory $backup | Out-Null
Get-ChildItem $packs -Include base.db.zst, manifest.json, manifest.sig -Recurse | Copy-Item -Destination $backup
$editions = Join-Path $app 'assets\editions'
$edBackup = Join-Path $backup 'editions'
New-Item -ItemType Directory $edBackup | Out-Null
Copy-Item (Join-Path $editions '*') $edBackup -ErrorAction SilentlyContinue
foreach ($id in 'tr-fr-hamidullah', 'tr-en-saheeh', 'tafsir-ar-muyassar') {
  foreach ($ext in 'db.zst', 'manifest.json', 'manifest.sig') {
    if (-not (Test-Path (Join-Path $Pack "editions\$id.$ext"))) { throw "missing $Pack\editions\$id.$ext" }
  }
}
try {
  Copy-Item (Join-Path $Pack 'base.db.zst'), (Join-Path $Pack 'manifest.json'), (Join-Path $Pack 'manifest.sig') $packs -Force
  Copy-Item (Join-Path $Pack 'editions\*') $editions -Force

  Push-Location $root
  cargo build -p muslimn-bridge --release
  Pop-Location

  Push-Location $app
  flutter build windows --release --build-name $version --build-number $build "--dart-define=MUSLIMN_PACK_KEYS=$keys"
  Pop-Location
} finally {
  Copy-Item (Join-Path $backup '*.*') $packs -Force -ErrorAction SilentlyContinue
  Remove-Item (Join-Path $editions '*') -Force -ErrorAction SilentlyContinue
  Copy-Item (Join-Path $edBackup '*') $editions -Force -ErrorAction SilentlyContinue
  Remove-Item $backup -Recurse -Force
}

$release = Join-Path $app 'build\windows\x64\runner\Release'
if (-not (Test-Path (Join-Path $release 'muslimn_bridge.dll'))) {
  Copy-Item (Join-Path $root 'target\release\muslimn_bridge.dll') $release
}
# App-local Visual C++ runtime, so a clean Windows needs no separate redistributable.
$crt = Get-ChildItem 'C:\Program Files\Microsoft Visual Studio\*\*\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT' -Directory -ErrorAction SilentlyContinue |
  Sort-Object FullName | Select-Object -Last 1
if ($crt) { Copy-Item (Join-Path $crt.FullName '*.dll') $release -Force } else { Write-Warning 'VC++ runtime not found; the installer will need vc_redist.x64' }

iscc "/DAppVersion=$version" "/DSourceDir=$release" "/DOutDir=$out" (Join-Path $root 'installer\windows\muslimn.iss')
if ($LASTEXITCODE -ne 0) { throw 'iscc failed' }

$zip = Join-Path $out "Muslimn-$version-windows-x64.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path (Join-Path $release '*') -DestinationPath $zip
Push-Location $out
Get-FileHash "Muslimn-$version-windows-x64.exe", $zip -Algorithm SHA256 |
  ForEach-Object { "$($_.Hash.ToLower())  $(Split-Path $_.Path -Leaf)" } | Set-Content SHA256SUMS-windows.txt
Pop-Location
Get-ChildItem $out
