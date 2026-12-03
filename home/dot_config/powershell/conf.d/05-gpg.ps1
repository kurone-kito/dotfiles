# GPG helper: expose the cache-priming script from ~/.local/bin.
# Re-read the agent configuration only when it changed since the last reload:
# a reload flushes the passphrase cache, so an unconditional reload on every
# profile load would discard the cache that gpg-cache primed. A recorded
# configuration that has since been removed also gets one reload, so the agent
# reverts to its defaults. On Unix the record uses the same cksum format and
# file name as the POSIX hook, so both hooks agree on one record. An unreadable
# configuration, or a directory at its path, skips the check without an error.
$script:DotfilesGpgCacheScript = Join-Path (
  (Join-Path (Join-Path $HOME '.local') 'bin')
) 'gpg-cache.ps1'

if ($env:GNUPGHOME) {
  $script:DotfilesGpgHome = $env:GNUPGHOME
} elseif ($env:OS -eq 'Windows_NT') {
  $script:DotfilesGpgHome = Join-Path $env:APPDATA 'gnupg'
} else {
  $script:DotfilesGpgHome = Join-Path $HOME '.gnupg'
}
$script:DotfilesGpgConf = Join-Path $script:DotfilesGpgHome 'gpg-agent.conf'
if ($env:OS -eq 'Windows_NT') {
  $script:DotfilesGpgRecordName = 'gpg-agent.conf.sha256'
} else {
  $script:DotfilesGpgRecordName = 'gpg-agent.conf.cksum'
}
if ($env:XDG_STATE_HOME) {
  $script:DotfilesGpgStateRoot = $env:XDG_STATE_HOME
} else {
  $script:DotfilesGpgStateRoot = Join-Path (Join-Path $HOME '.local') 'state'
}
$script:DotfilesGpgRecord = Join-Path (
  Join-Path $script:DotfilesGpgStateRoot 'dotfiles'
) $script:DotfilesGpgRecordName

if (Get-Command gpg-connect-agent -ErrorAction SilentlyContinue) {
  $script:DotfilesGpgSum = $null
  $script:DotfilesGpgRecorded = ''
  $script:DotfilesGpgReload = $false
  try {
    if (Test-Path -LiteralPath $script:DotfilesGpgRecord -PathType Leaf) {
      $script:DotfilesGpgRecorded = (
        Get-Content -LiteralPath $script:DotfilesGpgRecord -Raw -ErrorAction Stop
      ).Trim()
    }
  } catch {
    $script:DotfilesGpgRecorded = ''
  }
  try {
    if (Test-Path -LiteralPath $script:DotfilesGpgConf -PathType Leaf -ErrorAction SilentlyContinue) {
      if ($env:OS -eq 'Windows_NT') {
        $hash = (
          Get-FileHash -Algorithm SHA256 -LiteralPath $script:DotfilesGpgConf -ErrorAction Stop
        ).Hash
        $script:DotfilesGpgSum = "$script:DotfilesGpgConf $hash"
      } else {
        # Same output as the POSIX hook's `cksum < file`: "CRC SIZE".
        $cksumFields = (& cksum $script:DotfilesGpgConf 2>$null | Out-String).Trim() -split '\s+'
        if ($cksumFields.Count -ge 2) {
          $script:DotfilesGpgSum = "$script:DotfilesGpgConf $($cksumFields[0]) $($cksumFields[1])"
        }
      }
    } elseif (Test-Path -LiteralPath (Split-Path -Parent $script:DotfilesGpgConf) -PathType Container -ErrorAction SilentlyContinue) {
      # Removed since it was recorded. Test-Path also returns false when the
      # probe is denied, so only a confirmed not-found counts as removed.
      try {
        $null = Get-Item -LiteralPath $script:DotfilesGpgConf -Force -ErrorAction Stop
      } catch [System.Management.Automation.ItemNotFoundException] {
        # A record for another path says nothing about this one, so only a
        # record that names this path triggers a reload.
        $script:DotfilesGpgReload = $script:DotfilesGpgRecorded.StartsWith(
          "$script:DotfilesGpgConf ", [System.StringComparison]::Ordinal
        )
      }
    }
  } catch {
    $script:DotfilesGpgSum = $null
  }
  if ($script:DotfilesGpgSum -and $script:DotfilesGpgSum -ne $script:DotfilesGpgRecorded) {
    $script:DotfilesGpgReload = $true
  }
  if ($script:DotfilesGpgReload) {
    $global:LASTEXITCODE = $null
    try {
      & gpg-connect-agent reloadagent /bye 2>$null | Out-Null
    } catch {
    }
    if ($LASTEXITCODE -eq 0) {
      try {
        if ($script:DotfilesGpgSum) {
          $null = New-Item -ItemType Directory -Path (Split-Path -Parent $script:DotfilesGpgRecord) -Force -ErrorAction Stop
          Set-Content -LiteralPath $script:DotfilesGpgRecord -Value $script:DotfilesGpgSum -NoNewline -ErrorAction Stop
        } else {
          Remove-Item -LiteralPath $script:DotfilesGpgRecord -Force -ErrorAction SilentlyContinue
        }
      } catch {
      }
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
