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
# elevation, before the content goes in. /grant:r keeps the explicit entries
# of other accounts, so /reset removes them first. The file is emptied before
# that, because it has the directory's permissions until the last command.
if (Test-Path -LiteralPath $targetPath) {
  Clear-Content -LiteralPath $targetPath -ErrorAction SilentlyContinue
} else {
  New-Item -ItemType File -Path $targetPath | Out-Null
}
& icacls $targetPath /reset 2>&1 | Out-Null
$resetStatus = $LASTEXITCODE
& icacls $targetPath /inheritance:r /grant:r "${env:USERNAME}:(R,W)" 2>&1 | Out-Null
$grantStatus = $LASTEXITCODE
if ($resetStatus -ne 0 -or $grantStatus -ne 0) {
  Write-Warning "Failed to restrict permissions on ${targetPath} (icacls exit codes: $resetStatus, $grantStatus)"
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
# elevation, before the content goes in. /grant:r keeps the explicit entries
# of other accounts, so /reset removes them first. The file is emptied before
# that, because it has the directory's permissions until the last command.
if (Test-Path -LiteralPath $targetPath) {
  Clear-Content -LiteralPath $targetPath -ErrorAction SilentlyContinue
} else {
  New-Item -ItemType File -Path $targetPath | Out-Null
}
& icacls $targetPath /reset 2>&1 | Out-Null
$resetStatus = $LASTEXITCODE
& icacls $targetPath /inheritance:r /grant:r "${env:USERNAME}:(R,W)" 2>&1 | Out-Null
$grantStatus = $LASTEXITCODE
if ($resetStatus -ne 0 -or $grantStatus -ne 0) {
  Write-Warning "Failed to restrict permissions on ${targetPath} (icacls exit codes: $resetStatus, $grantStatus)"
}

@'
{"auths":{"registry.example.com":{"auth":"dXNlcjpwYXNz"}}}

'@ | Set-Content -Path $targetPath -NoNewline -Encoding UTF8
Write-Host "  done: deployed (user-only access)"
Record-State -Category 'secretFile' -Name 'docker-auth' -Path $targetPath

Write-Host "secret file deploy complete."
