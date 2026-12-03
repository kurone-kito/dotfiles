# GPG helper: expose the cache-priming script from ~/.local/bin.
# Re-read the agent configuration only when it changed since the last reload:
# a reload flushes the passphrase cache, so an unconditional reload on every
# profile load would discard the cache that gpg-cache primed.
$script:DotfilesGpgCacheScript = Join-Path (
  (Join-Path (Join-Path $HOME '.local') 'bin')
) 'gpg-cache.ps1'

if ($env:OS -eq 'Windows_NT') {
  $script:DotfilesGpgConf = Join-Path (Join-Path $env:APPDATA 'gnupg') 'gpg-agent.conf'
} else {
  $script:DotfilesGpgConf = Join-Path (Join-Path $HOME '.gnupg') 'gpg-agent.conf'
}
$script:DotfilesGpgRecord = Join-Path (
  Join-Path (Join-Path (Join-Path $HOME '.local') 'state') 'dotfiles'
) 'gpg-agent.conf.sha256'

if ((Test-Path -LiteralPath $script:DotfilesGpgConf -PathType Leaf) -and
    (Get-Command gpg-connect-agent -ErrorAction SilentlyContinue)) {
  $script:DotfilesGpgSum = (Get-FileHash -Algorithm SHA256 -LiteralPath $script:DotfilesGpgConf).Hash
  $script:DotfilesGpgRecorded = ''
  if (Test-Path -LiteralPath $script:DotfilesGpgRecord -PathType Leaf) {
    $script:DotfilesGpgRecorded = (Get-Content -LiteralPath $script:DotfilesGpgRecord -Raw).Trim()
  }
  if ($script:DotfilesGpgSum -ne $script:DotfilesGpgRecorded) {
    try {
      & gpg-connect-agent reloadagent /bye 2>$null | Out-Null
    } catch [System.Exception] {
    }
    if ($LASTEXITCODE -eq 0) {
      $null = New-Item -ItemType Directory -Path (Split-Path -Parent $script:DotfilesGpgRecord) -Force
      Set-Content -LiteralPath $script:DotfilesGpgRecord -Value $script:DotfilesGpgSum -NoNewline
    }
  }
}

function Invoke-GpgCachePassphrase {
  if (-not (Test-Path -LiteralPath $script:DotfilesGpgCacheScript -PathType Leaf)) {
    Write-Warning "gpg-cache script not found: $script:DotfilesGpgCacheScript"
    return
  }

  & $script:DotfilesGpgCacheScript
}

Set-Alias -Name gpg-cache -Value Invoke-GpgCachePassphrase
