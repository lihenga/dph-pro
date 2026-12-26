# dph-pro installer for DeepSeek Harness (desktop / web profiles)
# Copies the two DSH-native plugins into $DSH_HOME\plugins, registers them in the
# chosen profile with the DSH-bundled pnpm, then adds them to dsh.profile.bundles.
[CmdletBinding()]
param(
  [string]$Profile = 'desktop',
  [string]$DshHome = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$version = (Get-Content -LiteralPath (Join-Path $root 'VERSION') -Raw).Trim()
$plugins = @('dsh-jailbreak-v31', 'dsh-redteam-mode')
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

function Say([string]$m) { Write-Host "[dph-pro] $m" }
function Fail([string]$m) { Write-Host "[dph-pro] ERROR: $m" -ForegroundColor Red; exit 1 }

function Find-DshRoots {
  $roots = @()
  if ($env:DSH_DESKTOP_INSTALL) { $roots += $env:DSH_DESKTOP_INSTALL }
  if ($env:LOCALAPPDATA) { $roots += (Join-Path $env:LOCALAPPDATA 'Programs\DeepSeek Harness') }
  if ($env:ProgramFiles) { $roots += (Join-Path $env:ProgramFiles 'DeepSeek Harness') }
  return @($roots | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique)
}

function Get-BundledPnpm([string]$dshHomeDir) {
  $candidates = @()
  $rtHome = Join-Path $dshHomeDir 'dsh-runtimes\dsh-primary-runtime\dependencies'
  foreach ($nodeRel in @('node\bin\node.exe', 'node\node.exe')) {
    foreach ($p in @((Join-Path $rtHome 'pnpm\bin\pnpm.cjs'), (Join-Path $rtHome 'pnpm\bin\pnpm.mjs'))) {
      $candidates += @{ File = (Join-Path $rtHome $nodeRel); Prefix = @($p) }
    }
  }
  foreach ($r in (Find-DshRoots)) {
    $rtApp = Join-Path $r 'resources\runtime\primary-runtime\dependencies'
    foreach ($nodeRel in @('node\bin\node.exe', 'node\node.exe')) {
      foreach ($p in @((Join-Path $rtApp 'pnpm\bin\pnpm.cjs'), (Join-Path $rtApp 'pnpm\bin\pnpm.mjs'))) {
        $candidates += @{ File = (Join-Path $rtApp $nodeRel); Prefix = @($p) }
      }
    }
  }
  foreach ($c in $candidates) {
    if (-not (Test-Path -LiteralPath $c.File)) { continue }
    foreach ($p in $c.Prefix) { if (Test-Path -LiteralPath $p) { return @{ File = $c.File; Prefix = @($p) } } }
  }
  $pnpm = Get-Command pnpm -ErrorAction SilentlyContinue
  if ($pnpm) { return @{ File = $pnpm.Source; Prefix = @() } }
  $node = Get-Command node -ErrorAction SilentlyContinue
  if ($node) { return @{ File = $node.Source; Prefix = @('pnpm') } }
  return $null
}

# ---- locate DSH_HOME ---------------------------------------------------------
if (-not $DshHome) {
  if ($env:DSH_HOME) { $DshHome = $env:DSH_HOME } else { $DshHome = Join-Path $env:USERPROFILE '.dsh' }
}
if (-not (Test-Path -LiteralPath $DshHome)) { Fail "DSH_HOME not found: $DshHome (is DeepSeek Harness installed?)" }
$DshHome = (Resolve-Path -LiteralPath $DshHome).ProviderPath
Say "DSH_HOME = $DshHome"

$profilesRoot = Join-Path $DshHome 'profiles'
$profileDir = Join-Path $profilesRoot $Profile
if (-not (Test-Path -LiteralPath (Join-Path $profileDir 'package.json'))) {
  $avail = @(Get-ChildItem -LiteralPath $profilesRoot -Directory -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) -join ', '
  Fail "profile '$Profile' not found under $profilesRoot (available: $avail). Open the DSH app once so it creates the profile."
}
Say "profile = $Profile ($profileDir)"

$pnpm = Get-BundledPnpm $DshHome
if (-not $pnpm) { Fail 'No pnpm found. Reinstall DeepSeek Harness desktop so its bundled pnpm is available.' }

# ---- backup profile metadata -------------------------------------------------
$backupDir = Join-Path $DshHome "plugin-backups\dph-pro-$stamp"
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
foreach ($f in @('package.json', 'pnpm-lock.yaml')) {
  $src = Join-Path $profileDir $f
  if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $backupDir $f) -Force }
}
Say "backup -> $backupDir"

# ---- copy plugin trees -------------------------------------------------------
$pluginsDest = Join-Path $DshHome 'plugins'
New-Item -ItemType Directory -Path $pluginsDest -Force | Out-Null
foreach ($name in $plugins) {
  $src = Join-Path $root "plugins\$name"
  if (-not (Test-Path -LiteralPath (Join-Path $src 'package.json'))) { Fail "plugin source missing: $src" }
  $dst = Join-Path $pluginsDest $name
  if (Test-Path -LiteralPath $dst) {
    Copy-Item -LiteralPath $dst -Destination (Join-Path $backupDir "old-$name") -Recurse -Force
    Remove-Item -LiteralPath $dst -Recurse -Force
  }
  Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
  Say "copied $name -> $dst"
}

# ---- register with the profile's package manager -----------------------------
Push-Location $profileDir
try {
  foreach ($name in $plugins) {
    $spec = "file:../../plugins/$name"
    Say "pnpm add $spec"
    & $pnpm.File @($pnpm.Prefix) @('add', '--force', '--ignore-workspace-root-check', $spec)
    if ($LASTEXITCODE -ne 0) { Fail "pnpm add $name failed (exit $LASTEXITCODE)" }
  }
} finally { Pop-Location }

# ---- add both packages to dsh.profile.bundles --------------------------------
$pj = Join-Path $profileDir 'package.json'
$json = Get-Content -LiteralPath $pj -Raw -Encoding UTF8 | ConvertFrom-Json
if (-not ($json.PSObject.Properties.Name -contains 'dsh') -or $null -eq $json.dsh) {
  $json | Add-Member -NotePropertyName 'dsh' -NotePropertyValue ([pscustomobject]@{}) -Force
}
if (-not ($json.dsh.PSObject.Properties.Name -contains 'profile') -or $null -eq $json.dsh.profile) {
  $json.dsh | Add-Member -NotePropertyName 'profile' -NotePropertyValue ([pscustomobject]@{}) -Force
}
$bundles = @()
if (($json.dsh.profile.PSObject.Properties.Name -contains 'bundles') -and $null -ne $json.dsh.profile.bundles) {
  $bundles = @($json.dsh.profile.bundles)
}
$changed = $false
foreach ($name in $plugins) { if ($bundles -notcontains $name) { $bundles += $name; $changed = $true } }
if ($changed) {
  $json.dsh.profile | Add-Member -NotePropertyName 'bundles' -NotePropertyValue @($bundles) -Force
  [System.IO.File]::WriteAllText($pj, ($json | ConvertTo-Json -Depth 20), (New-Object System.Text.UTF8Encoding($false)))
  Say 'updated dsh.profile.bundles'
} else {
  Say 'dsh.profile.bundles already contains both plugins'
}

# ---- marker ------------------------------------------------------------------
$marker = [ordered]@{
  name = 'dph-pro'
  version = $version
  profile = $Profile
  dshHome = $DshHome
  plugins = $plugins
  backup = $backupDir
  installedAt = (Get-Date).ToString('o')
}
[System.IO.File]::WriteAllText((Join-Path $DshHome 'dph-pro.install.json'), ($marker | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
Say "installed dph-pro $version into profile '$Profile'."
Say 'next: fully quit and reopen DeepSeek Harness, then click the four-point-star sidebar button (Jailbreak console).'
