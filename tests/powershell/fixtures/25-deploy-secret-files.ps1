# Pre-rendered test fixture for run_onchange_after_25-deploy-secret-files.ps1.tmpl.
# Contains two hardcoded entries:
#   aws-credentials - deploys to .aws/credentials
#   docker-auth     - deploys to .docker/config.json
#
# This script is intentionally NOT a chezmoi template.
# It simulates what chezmoi would render when the following config
# is present in chezmoi.toml:
#
#   [data.secret]
#   manager = "bitwarden"
#
#   [data.secret.files.aws-credentials]
#   item = "AWS Credentials"
#   target = ".aws/credentials"
#   attachment = "credentials"
#
#   [data.secret.files.docker-auth]
#   item = "Docker Registry Auth"
#   target = ".docker/config.json"
#   attachment = "config.json"
#
# Set DOTFILES_TEST_HOME to redirect deployment to a test directory.

$deployHome = if ($env:DOTFILES_TEST_HOME) { $env:DOTFILES_TEST_HOME } else { $HOME }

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

$deployState = Join-Path $deployHome '.local/bin/secret-deploy-state.ps1'
function Record-State {
  param([string]$Category, [string]$Name, [string]$Path)
  if (-not (Test-Path $deployState)) { return }
  try { & $deployState record $Category $Name $Path | Out-Null } catch { }
}

Write-Host "==> aws-credentials: ~/.aws/credentials"

$targetPath = Join-Path $deployHome '.aws/credentials'
$targetDir = Split-Path -Parent $targetPath

if (-not (Test-Path $targetDir)) {
  New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
  & icacls $targetDir /inheritance:r /grant:r "${env:USERNAME}:(OI)(CI)F" 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) {
    Write-Warning "Failed to restrict permissions on ${targetDir} (icacls exit code: $LASTEXITCODE)"
  }
}

# Leave the file with only the current user's (R,W) entry, without admin
# elevation, before the content goes in. The whole DACL is replaced in
# one write. A step that gave the file the directory's permissions first, as
# icacls /reset does, would let another account open a handle that still reads
# the new content.
if (-not (Test-Path -LiteralPath $targetPath)) {
  New-Item -ItemType File -Path $targetPath | Out-Null
}
try {
  $acl = New-Object System.Security.AccessControl.FileSecurity
  $acl.SetAccessRuleProtection($true, $false)
  $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
        $me, 'Read, Write', 'Allow')))
  Set-FileDacl -Path $targetPath -Acl $acl
} catch {
  Write-Warning "Failed to restrict permissions on ${targetPath}: $($_.Exception.Message)"
}

@'
[default]
aws_access_key_id = AKIAEXAMPLE
aws_secret_access_key = wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY

'@ | Set-Content -Path $targetPath -NoNewline -Encoding UTF8
Write-Host "  done: deployed (user-only access)"
Record-State -Category 'secretFile' -Name 'aws-credentials' -Path $targetPath

Write-Host "==> docker-auth: ~/.docker/config.json"

$targetPath = Join-Path $deployHome '.docker/config.json'
$targetDir = Split-Path -Parent $targetPath

if (-not (Test-Path $targetDir)) {
  New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
  & icacls $targetDir /inheritance:r /grant:r "${env:USERNAME}:(OI)(CI)F" 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) {
    Write-Warning "Failed to restrict permissions on ${targetDir} (icacls exit code: $LASTEXITCODE)"
  }
}

# Leave the file with only the current user's (R,W) entry, without admin
# elevation, before the content goes in. The whole DACL is replaced in
# one write. A step that gave the file the directory's permissions first, as
# icacls /reset does, would let another account open a handle that still reads
# the new content.
if (-not (Test-Path -LiteralPath $targetPath)) {
  New-Item -ItemType File -Path $targetPath | Out-Null
}
try {
  $acl = New-Object System.Security.AccessControl.FileSecurity
  $acl.SetAccessRuleProtection($true, $false)
  $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
        $me, 'Read, Write', 'Allow')))
  Set-FileDacl -Path $targetPath -Acl $acl
} catch {
  Write-Warning "Failed to restrict permissions on ${targetPath}: $($_.Exception.Message)"
}

@'
{"auths":{"registry.example.com":{"auth":"dXNlcjpwYXNz"}}}

'@ | Set-Content -Path $targetPath -NoNewline -Encoding UTF8
Write-Host "  done: deployed (user-only access)"
Record-State -Category 'secretFile' -Name 'docker-auth' -Path $targetPath

Write-Host "secret file deploy complete."
