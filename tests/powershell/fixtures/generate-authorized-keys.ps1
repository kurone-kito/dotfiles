#!/usr/bin/env pwsh
# Pre-rendered test fixture for generate-authorized-keys.ps1.tmpl.
# Contains two hardcoded public key names:
#   primary.pub   - included when present
#   secondary.pub - included when present
$ErrorActionPreference = 'Stop'

# The .NET call writes the DACL alone, in one step. Set-Acl is not used: without
# elevation it fails with a SeSecurityPrivilege error on a file whose ACL is
# already protected.
function Set-FileDacl {
  param([string]$Path, [System.Security.AccessControl.FileSecurity]$Acl)
  $file = New-Object System.IO.FileInfo $Path
  if ($PSVersionTable.PSEdition -eq 'Core') {
    [System.IO.FileSystemAclExtensions]::SetAccessControl($file, $Acl)
  } else {
    $file.SetAccessControl($Acl)
  }
}

$homeDir = if ($env:AUTHORIZED_KEYS_HOME) {
  $env:AUTHORIZED_KEYS_HOME
} else {
  $HOME
}

$sshDir = Join-Path $homeDir '.ssh'
$authorized = Join-Path $sshDir 'authorized_keys'
# [System.IO.File] does not understand PS provider paths (e.g. TestDrive:\...),
# so resolve to a real filesystem path before using it with .NET I/O below.
$authorized = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($authorized)
$beginMarker = '# >>> chezmoi managed keys >>>'
$endMarker = '# <<< chezmoi managed keys <<<'

New-Item -ItemType Directory -Path $sshDir -Force | Out-Null

$managedLines = @()
foreach ($name in @('primary.pub', 'secondary.pub')) {
  $pubFile = Join-Path $sshDir $name
  if (Test-Path $pubFile) {
    $managedLines += (Get-Content -Path $pubFile -Raw).TrimEnd()
    Write-Host "  Added $name"
  } else {
    Write-Host "  Skipped $name (not found)"
  }
}

if ($managedLines.Count -eq 0) {
  Write-Warning 'No public keys were found; managed block will be empty.'
}

$existingLines = @()
if (Test-Path $authorized) {
  $existingLines = @(Get-Content -Path $authorized)
}

$beginCount = ($existingLines | Where-Object { $_ -eq $beginMarker }).Count
$endCount = ($existingLines | Where-Object { $_ -eq $endMarker }).Count
$markersPresent = ($beginCount -gt 0) -or ($endCount -gt 0)
$blockShapeOk = ($beginCount -eq 1) -and ($endCount -eq 1)

$beginIndex = [array]::LastIndexOf($existingLines, $beginMarker)
$endIndex = -1
if ($beginIndex -ge 0) {
  $endIndex = [array]::IndexOf($existingLines, $endMarker, $beginIndex + 1)
}
$hasValidBlock = ($beginIndex -ge 0) -and ($endIndex -gt $beginIndex)

if ($markersPresent -and -not $blockShapeOk) {
  Write-Warning "Malformed managed-key markers found in ${authorized}; remove the stale/duplicate markers manually. A valid block will be updated in place if one can be found, otherwise a fresh block is appended."
}

$outLines = @()
if ($hasValidBlock) {
  if ($beginIndex -gt 0) {
    $outLines += $existingLines[0..($beginIndex - 1)]
  }
  $outLines += $beginMarker
  $outLines += $managedLines
  $outLines += $endMarker
  if ($endIndex + 1 -lt $existingLines.Count) {
    $outLines += $existingLines[($endIndex + 1)..($existingLines.Count - 1)]
  }
} else {
  $outLines += $existingLines | Where-Object { $managedLines -notcontains $_ }
  $outLines += $beginMarker
  $outLines += $managedLines
  $outLines += $endMarker
}

$authorizedContent = ($outLines -join "`n") + "`n"
if ($IsWindows -ne $false) {
  if (-not (Test-Path -LiteralPath $authorized)) {
    New-Item -ItemType File -Path $authorized | Out-Null
  }
  try {
    $acl = New-Object System.Security.AccessControl.FileSecurity
    $acl.SetAccessRuleProtection($true, $false)
    $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
    $system = New-Object System.Security.Principal.SecurityIdentifier 'S-1-5-18'
    foreach ($rule in @(@($me, 'FullControl'), @($system, 'Read'))) {
      $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
            $rule[0], $rule[1], 'Allow')))
    }
    Set-FileDacl -Path $authorized -Acl $acl
  } catch {
    Write-Warning "Failed to set permissions on ${authorized}: $($_.Exception.Message)"
  }
}

[System.IO.File]::WriteAllText($authorized, $authorizedContent, [System.Text.UTF8Encoding]::new($false))

Write-Host 'authorized_keys generated.'

# Windows OpenSSH reads administrators_authorized_keys instead of this
# file for Administrators-group accounts; that copy is not updated
# automatically since this script runs unelevated. Emitted
# unconditionally (non-administrator accounts can disregard it) rather
# than trying to detect group membership from here.
Write-Warning 'Windows administrator accounts: run & "$HOME\.local\bin\sync-openssh-authorized-keys.ps1" (elevated) to propagate these keys into administrators_authorized_keys; see docs/sshd-config-setup.md.'
