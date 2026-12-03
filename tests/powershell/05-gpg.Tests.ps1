# Tests for the PowerShell GPG cache helper wrapper.
# Exercises: alias creation, missing script handling, delegation, and the
# gpg-agent config reload at profile load, which runs only when the agent
# configuration changed since the last recorded reload, or was removed after
# it was recorded.
#
# Paths come from $TestDrive (a real directory), not from the TestDrive: drive,
# so Windows and Unix resolve them the same way.

BeforeAll {
  $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
  $script:Subject = Join-Path (
    (Join-Path (Join-Path (Join-Path $repoRoot 'home') 'dot_config') 'powershell\conf.d')
  ) '05-gpg.ps1'

  function script:Test-IsWindowsHost {
    return ($env:OS -eq 'Windows_NT')
  }

  # The configuration path and the record name, as the hook computes them.
  function script:Get-GpgConfPath {
    if ($env:GNUPGHOME) {
      return (Join-Path $env:GNUPGHOME 'gpg-agent.conf')
    }
    if (Test-IsWindowsHost) {
      return (Join-Path (Join-Path $env:APPDATA 'gnupg') 'gpg-agent.conf')
    }
    return (Join-Path (Join-Path $HOME '.gnupg') 'gpg-agent.conf')
  }

  function script:Get-GpgRecordPath {
    $name = if (Test-IsWindowsHost) { 'gpg-agent.conf.sha256' } else { 'gpg-agent.conf.cksum' }
    return (Join-Path (Join-Path $script:StateRoot 'dotfiles') $name)
  }

  # The checksum the hook records for a configuration file.
  function script:Get-GpgConfSum {
    param([string]$Path)
    if (Test-IsWindowsHost) {
      return "$Path $((Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash)"
    }
    $fields = (& cksum $Path | Out-String).Trim() -split '\s+'
    return "$Path $($fields[0]) $($fields[1])"
  }

  function script:New-GpgConfFixture {
    param([string]$Content = 'default-cache-ttl 86400')
    $path = Get-GpgConfPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force
    Set-Content -LiteralPath $path -Value $Content -NoNewline
    return $path
  }

  function script:Set-GpgAgentMock {
    param([int]$ReloadExitCode = 0)
    $script:AgentCalls = [System.Collections.Generic.List[string]]::new()
    $script:AgentReloadExitCode = $ReloadExitCode
    function script:gpg-connect-agent {
      $script:AgentCalls.Add(($args -join ' '))
      $global:LASTEXITCODE = if ($args[0] -eq 'reloadagent') { $script:AgentReloadExitCode } else { 0 }
    }
    Mock Get-Command {
      [pscustomobject]@{ Name = 'gpg-connect-agent'; CommandType = 'Function' }
    } -ParameterFilter { $Name -eq 'gpg-connect-agent' }
  }
}

Describe '05-gpg' {

  BeforeEach {
    $script:OriginalHome = $HOME
    $script:OriginalAppData = $env:APPDATA
    $script:OriginalXdgState = $env:XDG_STATE_HOME
    $script:OriginalGnupgHome = $env:GNUPGHOME
    Remove-Item Env:\GNUPGHOME -ErrorAction SilentlyContinue
    Remove-Item Function:\Invoke-GpgCachePassphrase -ErrorAction SilentlyContinue
    Remove-Item Alias:\gpg-cache -ErrorAction SilentlyContinue

    $script:CaseRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    $script:HomeRoot = Join-Path $script:CaseRoot 'home'
    $script:AppDataRoot = Join-Path $script:CaseRoot 'appdata'
    $script:StateRoot = Join-Path $script:CaseRoot 'state'
    $null = New-Item -ItemType Directory -Path $script:HomeRoot, $script:AppDataRoot, $script:StateRoot -Force

    Set-Variable -Name HOME -Value $script:HomeRoot -Scope Global -Force
    $env:APPDATA = $script:AppDataRoot
    $env:XDG_STATE_HOME = $script:StateRoot
  }

  AfterEach {
    Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force
    $env:APPDATA = $script:OriginalAppData
    $env:XDG_STATE_HOME = $script:OriginalXdgState
    $env:GNUPGHOME = $script:OriginalGnupgHome
    Remove-Item Function:\Invoke-GpgCachePassphrase -ErrorAction SilentlyContinue
    Remove-Item Alias:\gpg-cache -ErrorAction SilentlyContinue
  }

  It 'creates the gpg-cache alias pointing to Invoke-GpgCachePassphrase' {
    Mock Get-Command { $null } -ParameterFilter { $Name -eq 'gpg-connect-agent' }

    . $script:Subject

    $alias = Get-Alias -Name gpg-cache -ErrorAction SilentlyContinue
    $alias | Should -Not -BeNullOrEmpty
    $alias.ReferencedCommand.Name | Should -Be 'Invoke-GpgCachePassphrase'
  }

  It 'warns and returns early when the helper script is missing' {
    Mock Get-Command { $null } -ParameterFilter { $Name -eq 'gpg-connect-agent' }

    . $script:Subject

    $result = Invoke-GpgCachePassphrase 3>&1
    $result | Where-Object { $_ -is [System.Management.Automation.WarningRecord] } |
      Select-Object -ExpandProperty Message |
      Should -BeLike '*gpg-cache script not found*'
  }

  It 'invokes the helper script when it exists' {
    Mock Get-Command { $null } -ParameterFilter { $Name -eq 'gpg-connect-agent' }

    $scriptPath = Join-Path (Join-Path $HOME '.local') 'bin'
    $null = New-Item -ItemType Directory -Path $scriptPath -Force
    $scriptPath = Join-Path $scriptPath 'gpg-cache.ps1'
    Set-Content -Path $scriptPath -Value "Write-Output 'script-invoked'"

    . $script:Subject

    $output = (Invoke-GpgCachePassphrase) 6>&1 | Out-String
    $output | Should -Match 'script-invoked'
  }

  It 'reloads the agent once when gpg-agent.conf has no recorded checksum' {
    $null = New-GpgConfFixture
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
    Test-Path -LiteralPath (Get-GpgRecordPath) | Should -BeTrue
  }

  It 'does not reload the agent when gpg-agent.conf matches the recorded checksum' {
    $conf = New-GpgConfFixture
    $record = Get-GpgRecordPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $record) -Force
    Set-Content -LiteralPath $record -Value (Get-GpgConfSum -Path $conf) -NoNewline
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
  }

  It 'reloads the agent when gpg-agent.conf differs from the recorded checksum' {
    $null = New-GpgConfFixture
    $record = Get-GpgRecordPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $record) -Force
    Set-Content -LiteralPath $record -Value 'STALE' -NoNewline
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
  }

  # Unix only, and not as root: root ignores directory permissions.
  It 'does not reload when the recorded configuration cannot be probed' -Skip:(($IsWindows -ne $false) -or ((& id -u) -eq '0')) {
    $conf = New-GpgConfFixture
    $record = Get-GpgRecordPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $record) -Force
    Set-Content -LiteralPath $record -Value (Get-GpgConfSum -Path $conf) -NoNewline
    $dir = Split-Path -Parent $conf
    & chmod 000 $dir
    try {
      Set-GpgAgentMock

      { . $script:Subject } | Should -Not -Throw
      $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
    } finally {
      & chmod 700 $dir
    }
  }

  It 'reloads the agent when the record was written for another GnuPG home' {
    $conf = New-GpgConfFixture
    $record = Get-GpgRecordPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $record) -Force
    # Same contents, different path: only the recorded path differs.
    $other = Join-Path (Join-Path $script:CaseRoot 'elsewhere') 'gpg-agent.conf'
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $other) -Force
    Set-Content -LiteralPath $other -Value 'default-cache-ttl 86400' -NoNewline
    Set-Content -LiteralPath $record -Value (Get-GpgConfSum -Path $other) -NoNewline
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
  }

  It 'does not reload when gpg-agent.conf is missing and no record names its path' {
    $record = Get-GpgRecordPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $record) -Force
    Set-Content -LiteralPath $record -Value 'STALE' -NoNewline
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
    Get-Content -LiteralPath $record -Raw | Should -Be 'STALE'
  }

  It 'reloads the agent once and forgets the record when the recorded gpg-agent.conf was removed' {
    $conf = New-GpgConfFixture
    $record = Get-GpgRecordPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $record) -Force
    Set-Content -LiteralPath $record -Value (Get-GpgConfSum -Path $conf) -NoNewline
    Remove-Item -LiteralPath $conf -Force
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
    Test-Path -LiteralPath $record | Should -BeFalse
  }

  It 'keeps the record when the reload fails after gpg-agent.conf was removed' {
    $conf = New-GpgConfFixture
    $record = Get-GpgRecordPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $record) -Force
    Set-Content -LiteralPath $record -Value (Get-GpgConfSum -Path $conf) -NoNewline
    Remove-Item -LiteralPath $conf -Force
    Set-GpgAgentMock -ReloadExitCode 1

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
    Test-Path -LiteralPath $record | Should -BeTrue
  }

  It 'records a normalized configuration path for a GNUPGHOME with a trailing separator' {
    $gnupgDir = Join-Path $script:CaseRoot 'gnupghome'
    $null = New-Item -ItemType Directory -Path $gnupgDir -Force
    Set-Content -LiteralPath (Join-Path $gnupgDir 'gpg-agent.conf') -Value 'default-cache-ttl 86400' -NoNewline
    $env:GNUPGHOME = $gnupgDir + [System.IO.Path]::DirectorySeparatorChar
    Set-GpgAgentMock

    . $script:Subject

    $recorded = (Get-Content -LiteralPath (Get-GpgRecordPath) -Raw).Trim()
    $expected = (Join-Path $gnupgDir 'gpg-agent.conf') + ' '
    $recorded.StartsWith($expected, [System.StringComparison]::Ordinal) | Should -BeTrue
  }

  It 'reads gpg-agent.conf from GNUPGHOME when it is set' {
    $env:GNUPGHOME = Join-Path $script:CaseRoot 'gnupghome'
    $null = New-Item -ItemType Directory -Path $env:GNUPGHOME -Force
    Set-Content -LiteralPath (Join-Path $env:GNUPGHOME 'gpg-agent.conf') -Value 'default-cache-ttl 86400' -NoNewline
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
  }

  It 'skips the check without an error when the configuration path is a directory' {
    $conf = Get-GpgConfPath
    $null = New-Item -ItemType Directory -Path $conf -Force
    $record = Get-GpgRecordPath
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $record) -Force
    Set-Content -LiteralPath $record -Value "$conf 1 2" -NoNewline
    Set-GpgAgentMock

    { . $script:Subject } | Should -Not -Throw
    $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
    Get-Content -LiteralPath $record -Raw | Should -Be "$conf 1 2"
  }
}
