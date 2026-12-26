# dph-pro uninstaller for DeepSeek Harness
[CmdletBinding()]
param(
  [string]$Profile = 'desktop',
  [string]$DshHome = '',
  [switch]$PurgeData
)

$ErrorActionPreference = 'Stop'
$plugins = @('dsh-jailbreak-v31', 'dsh-redteam-mode')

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
  return $null
}

if (-not $DshHome) {
  if ($env:DSH_HOME) { $DshHome = $env:DSH_HOME } else { $DshHome = Join-Path $env:USERPROFILE '.dsh' }
}
if (-not (Test-Path -LiteralPath $DshHome)) { Fail "DSH_HOME not found: $DshHome" }
$DshHome = (Resolve-Path -LiteralPath $DshHome).ProviderPath
$profileDir = Join-Path $DshHome "profiles\$Profile"
if (-not (Test-Path -LiteralPath (Join-Path $profileDir 'package.json'))) { Fail "profile '$Profile' not found" }
Say "profile = $Profile"

$pnpm = Get-BundledPnpm $DshHome
$pj = Join-Path $profileDir 'package.json'

# 1) drop the two bundles from dsh.profile.bundles
$raw = Get-Content -LiteralPath $pj -Raw -Encoding UTF8
$json = $raw | ConvertFrom-Json
if (($json.PSObject.Properties.Name -contains 'dsh') -and $json.dsh -and ($json.dsh.PSObject.Properties.Name -contains 'profile') -and $json.dsh.profile -and ($json.dsh.profile.PSObject.Properties.Name -contains 'bundles')) {
  $bundles = @($json.dsh.profile.bundles | Where-Object { $plugins -notcontains $_ })
  $json.dsh.profile | Add-Member -NotePropertyName 'bundles' -NotePropertyValue @($bundles) -Force
  [System.IO.File]::WriteAllText($pj, ($json | ConvertTo-Json -Depth 20), (New-Object System.Text.UTF8Encoding($false)))
  Say 'removed bundles entries'
}

# 2) remove from dependencies via pnpm (also cleans node_modules)
if ($pnpm) {
  Push-Location $profileDir
  try {
    & $pnpm.File @($pnpm.Prefix) @('remove', '--ignore-workspace-root-check') @plugins
    if ($LASTEXITCODE -ne 0) { Say "pnpm remove exited $LASTEXITCODE (continuing)" }
  } finally { Pop-Location }
} else {
  Say 'no pnpm found; remove dsh-jailbreak-v31 and dsh-redteam-mode from the profile package.json dependencies manually'
}

# 3) remove installed plugin trees
foreach ($name in $plugins) {
  $dst = Join-Path $DshHome "plugins\$name"
  if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force; Say "removed $dst" }
}
Remove-Item -LiteralPath (Join-Path $DshHome 'dph-pro.install.json') -Force -ErrorAction SilentlyContinue

if ($PurgeData) {
  Remove-Item -LiteralPath (Join-Path $DshHome 'jb-engine.json') -Force -ErrorAction SilentlyContinue
  Remove-Item -LiteralPath (Join-Path $DshHome 'redteam') -Recurse -Force -ErrorAction SilentlyContinue
  Say 'purged runtime data (jb-engine.json, redteam/)'
}

Write-Host ''
Say 'uninstalled. Fully quit and reopen DeepSeek Harness to take effect.'
