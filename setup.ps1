<#
.SYNOPSIS
  KeyRoute setup for Claude Code (Windows PowerShell 5.1+ / PowerShell 7).
  https://github.com/KeyRoute-io/claude-code-cursor-api-guide

.DESCRIPTION
  Writes ANTHROPIC_BASE_URL and ANTHROPIC_AUTH_TOKEN into the "env" block of
  %USERPROFILE%\.claude\settings.json (or $env:CLAUDE_CONFIG_DIR\settings.json),
  keeping every other setting untouched. Backs up an existing settings.json first.
  -Uninstall removes only what this script set and restores previous values.
  Optional check: one GET to https://api.keyroute.io/v1/models with your key.
  The key is never sent anywhere else. No administrator rights needed.

.EXAMPLE
  .\setup.ps1
  .\setup.ps1 -Check
  .\setup.ps1 -Uninstall
  .\setup.ps1 -Status
#>
[CmdletBinding()]
param(
  [switch]$Uninstall,
  [switch]$Check,
  [switch]$Status,
  [switch]$Verify,
  [switch]$NoVerify
)

$ErrorActionPreference = 'Stop'
$BaseUrl = 'https://api.keyroute.io'
$ConfigDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$Settings = Join-Path $ConfigDir 'settings.json'
$StatePath = Join-Path $ConfigDir '.keyroute-setup-state.json'
$Managed = @('ANTHROPIC_BASE_URL', 'ANTHROPIC_AUTH_TOKEN')
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Fail([string]$Message) {
  [Console]::Error.WriteLine("Error: $Message")
  exit 1
}

function Read-JsonObject([string]$Path) {
  $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
  if ([string]::IsNullOrWhiteSpace($raw)) { return [ordered]@{} }
  try {
    $obj = ConvertFrom-Json -InputObject $raw
  } catch {
    Fail "$Path is not valid JSON. Nothing was changed. Fix the file (for example remove comments or trailing commas) and run again."
  }
  if ($null -eq $obj -or -not ($obj -is [System.Management.Automation.PSCustomObject])) {
    Fail "$Path does not contain a JSON object. Nothing was changed."
  }
  return (ConvertTo-Ordered $obj)
}

function ConvertTo-Ordered($Value) {
  if ($Value -is [System.Management.Automation.PSCustomObject]) {
    $o = [ordered]@{}
    foreach ($p in $Value.PSObject.Properties) { $o[$p.Name] = ConvertTo-Ordered $p.Value }
    return $o
  }
  if ($Value -is [System.Collections.IList]) {
    $list = @()
    foreach ($item in $Value) { $list += ,(ConvertTo-Ordered $item) }
    return ,$list
  }
  return $Value
}

function Protect-File([string]$Path) {
  if ($IsWindows -or $PSVersionTable.PSVersion.Major -lt 6) {
    try {
      $acl = Get-Acl -LiteralPath $Path
      $acl.SetAccessRuleProtection($true, $false)
      foreach ($rule in @($acl.Access)) { [void]$acl.RemoveAccessRule($rule) }
      $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
      $rule = New-Object System.Security.AccessControl.FileSystemAccessRule($me, 'FullControl', 'Allow')
      $acl.AddAccessRule($rule)
      Set-Acl -LiteralPath $Path -AclObject $acl
    } catch {
      Write-Warning "Could not restrict permissions on $Path : $($_.Exception.Message)"
    }
  } else {
    & chmod 600 $Path
  }
}

function Write-JsonFile([string]$Path, $Data) {
  $json = ConvertTo-Json -InputObject $Data -Depth 100
  $tmp = "$Path.keyroute-tmp"
  [System.IO.File]::WriteAllText($tmp, $json + "`n", $Utf8NoBom)
  Move-Item -LiteralPath $tmp -Destination $Path -Force
  Protect-File $Path
}

function Read-Key {
  $secure = Read-Host -Prompt 'Paste your KeyRoute API key (sk-..., input hidden)' -AsSecureString
  $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  try { $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
  finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
  $plain = ([string]$plain).Trim()
  if (-not $plain) { Fail 'no key entered; nothing changed.' }
  if ($plain -notmatch '^[A-Za-z0-9._-]+$') { Fail 'the key contains unexpected characters; nothing changed.' }
  return $plain
}

function Test-Key([string]$Key) {
  try {
    $resp = Invoke-WebRequest -UseBasicParsing -Uri "$BaseUrl/v1/models" -Headers @{ Authorization = "Bearer $Key" } -TimeoutSec 20
    $n = '?'
    try { $n = @((ConvertFrom-Json -InputObject $resp.Content).data).Count } catch {}
    Write-Host "Key check OK: the KeyRoute API accepted the key ($n models listed for it)."
  } catch {
    $code = $null
    if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
    if ($code -eq 401 -or $code -eq 403) {
      Write-Host "Key check FAILED (HTTP $code): the key was rejected. Check that you copied the full key."
    } elseif ($code) {
      Write-Host "Key check returned HTTP $code."
    } else {
      Write-Host "Key check could not reach $BaseUrl (network error)."
    }
  }
}

function Get-EnvBlock($Data) {
  if (-not $Data.Contains('env') -or $null -eq $Data['env']) { return [ordered]@{} }
  if (-not ($Data['env'] -is [System.Collections.IDictionary])) {
    Fail "`"env`" in $Settings is not a JSON object. Nothing was changed."
  }
  return $Data['env']
}

if ($Check) {
  Test-Key (Read-Key)
  exit 0
}

if ($Status) {
  Write-Host "Settings file: $Settings$(if (-not (Test-Path -LiteralPath $Settings)) { ' (does not exist)' })"
  if (Test-Path -LiteralPath $Settings) {
    try {
      $d = Read-JsonObject $Settings
      $e = Get-EnvBlock $d
      $b = if ($e.Contains('ANTHROPIC_BASE_URL')) { $e['ANTHROPIC_BASE_URL'] } else { '(not set)' }
      Write-Host "  ANTHROPIC_BASE_URL:   $b"
      $t = if ($e.Contains('ANTHROPIC_AUTH_TOKEN')) { [string]$e['ANTHROPIC_AUTH_TOKEN'] } else { '' }
      $masked = if ($t.Length -gt 12) { $t.Substring(0, 6) + '...' + $t.Substring($t.Length - 4) } elseif ($t) { '(set)' } else { '(not set)' }
      Write-Host "  ANTHROPIC_AUTH_TOKEN: $masked"
      if ($e.Contains('ANTHROPIC_API_KEY') -and $e['ANTHROPIC_API_KEY']) { Write-Host '  ANTHROPIC_API_KEY:    (set)' }
    } catch {
      Write-Host "  Could not parse settings.json: $($_.Exception.Message)"
    }
  }
  Write-Host "Configured by setup script: $(if (Test-Path -LiteralPath $StatePath) { 'yes' } else { 'no' })"
  exit 0
}

if ($Uninstall) {
  if (-not (Test-Path -LiteralPath $StatePath)) {
    Write-Host "Nothing to undo: this script has not configured $Settings (no state file)."
    Write-Host 'If you configured Claude Code manually, remove ANTHROPIC_BASE_URL and ANTHROPIC_AUTH_TOKEN from the env block yourself.'
    exit 0
  }
  $state = Read-JsonObject $StatePath
  if (-not (Test-Path -LiteralPath $Settings)) {
    Remove-Item -LiteralPath $StatePath -Force
    Write-Host 'settings.json no longer exists; removed the setup state file.'
    exit 0
  }
  $data = Read-JsonObject $Settings
  $envBlock = Get-EnvBlock $data
  $written = if ($state.Contains('written')) { $state['written'] } else { [ordered]@{} }
  $prev = if ($state.Contains('previous')) { $state['previous'] } else { [ordered]@{} }
  $kept = @()
  foreach ($k in $Managed) {
    if ($envBlock.Contains($k) -and $written.Contains($k) -and ([string]$envBlock[$k] -ne [string]$written[$k])) {
      $kept += $k
      continue
    }
    $p = if ($prev.Contains($k)) { $prev[$k] } else { $null }
    if ($p -and $p['present']) { $envBlock[$k] = $p['value'] } else { $envBlock.Remove($k) }
  }
  if ($envBlock.Count -gt 0 -or $state['env_existed']) { $data['env'] = $envBlock } else { $data.Remove('env') }

  if ($data.Count -eq 0 -and -not $state['settings_existed']) {
    Remove-Item -LiteralPath $Settings -Force
    Write-Host "Removed $Settings (it did not exist before setup)."
  } else {
    Write-JsonFile $Settings $data
    Write-Host "Restored $Settings"
  }
  Remove-Item -LiteralPath $StatePath -Force
  if ($state['backup']) { Write-Host "Your original backup is kept at: $($state['backup'])" }
  foreach ($k in $kept) { Write-Host "Note: $k was changed after setup, so it was left as is." }
  exit 0
}

# ---- install ----
$Key = Read-Key

if (-not (Test-Path -LiteralPath $ConfigDir)) { New-Item -ItemType Directory -Path $ConfigDir | Out-Null }

$existed = Test-Path -LiteralPath $Settings -PathType Leaf
$data = if ($existed) { Read-JsonObject $Settings } else { [ordered]@{} }
$envExisted = $data.Contains('env') -and $null -ne $data['env']
$envBlock = Get-EnvBlock $data

$state = $null
if (Test-Path -LiteralPath $StatePath) { $state = Read-JsonObject $StatePath }

$backupPath = $null
if ($null -eq $state) {
  if ($existed) {
    $ts = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backupPath = "$Settings.keyroute-backup-$ts"
    Copy-Item -LiteralPath $Settings -Destination $backupPath
    Protect-File $backupPath
  }
  $prev = [ordered]@{}
  foreach ($k in $Managed) {
    if ($envBlock.Contains($k)) { $prev[$k] = [ordered]@{ present = $true; value = $envBlock[$k] } }
    else { $prev[$k] = [ordered]@{ present = $false } }
  }
  $state = [ordered]@{
    version = 1
    settings_existed = $existed
    env_existed = $envExisted
    previous = $prev
    backup = $backupPath
  }
}

$warnings = @()
if ($envBlock.Contains('ANTHROPIC_API_KEY')) {
  $warnings += 'settings.json env also sets ANTHROPIC_API_KEY. Two credentials can conflict; consider removing it or run /status in Claude Code.'
}
if ($env:ANTHROPIC_API_KEY) { $warnings += 'ANTHROPIC_API_KEY is set in your current environment.' }
if ($env:ANTHROPIC_BASE_URL -and $env:ANTHROPIC_BASE_URL.TrimEnd('/') -ne $BaseUrl) {
  $warnings += "ANTHROPIC_BASE_URL is set in your current environment with a different value ($($env:ANTHROPIC_BASE_URL))."
}

$envBlock['ANTHROPIC_BASE_URL'] = $BaseUrl
$envBlock['ANTHROPIC_AUTH_TOKEN'] = $Key
$data['env'] = $envBlock
$state['written'] = [ordered]@{ ANTHROPIC_BASE_URL = $BaseUrl; ANTHROPIC_AUTH_TOKEN = $Key }

Write-JsonFile $Settings $data
Write-JsonFile $StatePath $state

Write-Host "Configured Claude Code: $Settings"
if ($backupPath) { Write-Host "Backup of your previous settings: $backupPath" }
foreach ($w in $warnings) { Write-Host "Note: $w" }

$doVerify = $false
if ($Verify) { $doVerify = $true }
elseif (-not $NoVerify -and [Environment]::UserInteractive) {
  $ans = Read-Host 'Check the key against the KeyRoute API now? [y/N]'
  if ($ans -match '^(y|yes)$') { $doVerify = $true }
}
if ($doVerify) { Test-Key $Key }

Write-Host ''
Write-Host 'Next: open a new terminal, run  claude  and then  /status .'
Write-Host "The `"Anthropic base URL`" line should show $BaseUrl."
Write-Host 'Undo anytime:  .\setup.ps1 -Uninstall'
