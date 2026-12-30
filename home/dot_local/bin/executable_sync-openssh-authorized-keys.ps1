#!/usr/bin/env pwsh
# Sync per-user authorized_keys into ProgramData for Windows admin SSH logins.
# This script requires Windows (ProgramData, icacls, NTFS ACLs).
[CmdletBinding(SupportsShouldProcess)]
param(
  [Parameter()]
  [string] $Source
)

if ($IsWindows -eq $false) {
  Write-Warning 'sync-openssh-authorized-keys: this script is Windows-only; skipping.'
  exit 0
}
$ErrorActionPreference = 'Stop'

$script:AdministratorsSid = 'S-1-5-32-544'
$script:SystemSid = 'S-1-5-18'
$script:AdministratorsAuthorizedKeysPath = Join-Path `
  $env:ProgramData 'ssh\administrators_authorized_keys'

function Test-DotfilesAdminElevation {
  $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $principal = [Security.Principal.WindowsPrincipal]::new($identity)
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-DotfilesAuthorizedKeysSource {
  param([string] $Path)

  if ([string]::IsNullOrWhiteSpace($Path)) {
    return Join-Path (Join-Path $HOME '.ssh') 'authorized_keys'
  }

  return [IO.Path]::GetFullPath($Path)
}

# Leaves the file with only Administrators (F) and SYSTEM (F). The .NET call
# writes the DACL alone, in one step. Set-Acl is not used: it can fail with a
# SeSecurityPrivilege error on a file whose ACL is already protected.
function Set-DotfilesAdministratorsAcl {
  param([Parameter(Mandatory)][string] $Path)

  $acl = New-Object System.Security.AccessControl.FileSecurity
  $acl.SetAccessRuleProtection($true, $false)
  foreach ($sid in $script:AdministratorsSid, $script:SystemSid) {
    $account = New-Object System.Security.Principal.SecurityIdentifier $sid
    $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
          $account, 'FullControl', 'Allow')))
  }

  $file = New-Object System.IO.FileInfo $Path
  if ($PSVersionTable.PSEdition -eq 'Core') {
    [System.IO.FileSystemAclExtensions]::SetAccessControl($file, $acl)
  } else {
    $file.SetAccessControl($acl)
  }
}

function Sync-DotfilesAdministratorsAuthorizedKeys {
  param(
    [Parameter(Mandatory)]
    [string] $SourcePath,

    [Parameter()]
    [string] $DestinationPath = $script:AdministratorsAuthorizedKeysPath
  )

  if (-not (Test-Path -LiteralPath $SourcePath -PathType Leaf)) {
    throw "Source authorized_keys not found: $SourcePath"
  }

  $destinationDir = Split-Path -Parent $DestinationPath
  if (-not (Test-Path -LiteralPath $destinationDir -PathType Container)) {
    New-Item -ItemType Directory -Path $destinationDir -Force | Out-Null
  }

  # .NET resolves paths against the process directory, not the PowerShell one.
  $paths = $ExecutionContext.SessionState.Path
  $content = [System.IO.File]::ReadAllBytes(
    $paths.GetUnresolvedProviderPathFromPSPath($SourcePath))
  $destination = $paths.GetUnresolvedProviderPathFromPSPath($DestinationPath)

  if (Test-Path -LiteralPath $destination -PathType Leaf) {
    $item = Get-Item -LiteralPath $destination -Force
    if ($item.IsReadOnly) { $item.IsReadOnly = $false }
  }

  # Open for writing first, then restrict, then write through the same handle.
  # The content goes in only after the ACL is in place, and a failure leaves
  # the old content. An open handle keeps its access, so this also works where
  # the new ACL would no longer let the caller open the file.
  $stream = [System.IO.File]::Open($destination, 'OpenOrCreate', 'Write', 'None')
  try {
    try {
      Set-DotfilesAdministratorsAcl -Path $destination
    } catch {
      throw "Failed to set permissions on ${DestinationPath}: $($_.Exception.Message)"
    }
    $stream.SetLength(0)
    $stream.Write($content, 0, $content.Length)
  } finally {
    $stream.Dispose()
  }

  return $DestinationPath
}

if ($env:DOTFILES_TEST_OPENSSH_AUTHORIZED_KEYS_SKIP_MAIN -ne '1') {
  if (-not (Test-DotfilesAdminElevation)) {
    Write-Error 'This script requires administrator elevation. Re-run from an elevated prompt.'
    exit 1
  }

  $sourcePath = Get-DotfilesAuthorizedKeysSource -Path $Source

  if ($PSCmdlet.ShouldProcess(
      $script:AdministratorsAuthorizedKeysPath,
      "Sync administrator authorized_keys from $sourcePath"
    )) {
    $destinationPath = Sync-DotfilesAdministratorsAuthorizedKeys `
      -SourcePath $sourcePath
    Write-Host "OpenSSH administrator authorized_keys synced to: $destinationPath"
  }
}
