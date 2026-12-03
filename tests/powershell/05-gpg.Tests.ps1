# Tests for the PowerShell GPG cache helper wrapper.
# Exercises: alias creation, missing script handling, delegation, and the
# gpg-agent config reload at profile load, which runs only when the agent
# configuration changed since the last recorded reload.

BeforeAll {
  $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
  $script:Subject = Join-Path (
    (Join-Path (Join-Path (Join-Path $repoRoot 'home') 'dot_config') 'powershell\conf.d')
  ) '05-gpg.ps1'

  # The configuration path the hook reads: APPDATA on Windows, HOME elsewhere.
  function script:New-GpgConfFixture {
    param([string]$Content = 'default-cache-ttl 86400')
    if ($env:OS -eq 'Windows_NT') {
      $dir = 'TestDrive:\appdata\gnupg'
    } else {
      $dir = 'TestDrive:\home\.gnupg'
    }
    $null = New-Item -ItemType Directory -Path $dir -Force
    $path = Join-Path $dir 'gpg-agent.conf'
    Set-Content -LiteralPath $path -Value $Content -NoNewline
    return $path
  }

  function script:Set-GpgAgentMock {
    $script:AgentCalls = [System.Collections.Generic.List[string]]::new()
    function script:gpg-connect-agent {
      $script:AgentCalls.Add(($args -join ' '))
      $global:LASTEXITCODE = 0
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
    Remove-Item Function:\Invoke-GpgCachePassphrase -ErrorAction SilentlyContinue
    Remove-Item Alias:\gpg-cache -ErrorAction SilentlyContinue
    Set-Variable -Name HOME -Value 'TestDrive:\home' -Scope Global -Force
    $env:APPDATA = 'TestDrive:\appdata'
    $env:XDG_STATE_HOME = 'TestDrive:\state'
    Remove-Item -LiteralPath 'TestDrive:\home', 'TestDrive:\appdata', 'TestDrive:\state' -Recurse -Force -ErrorAction SilentlyContinue
  }

  AfterEach {
    Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force
    $env:APPDATA = $script:OriginalAppData
    $env:XDG_STATE_HOME = $script:OriginalXdgState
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

    $scriptPath = Join-Path (Join-Path (Join-Path $HOME '.local') 'bin') 'gpg-cache.ps1'
    $null = New-Item -ItemType Directory -Path (Split-Path -Parent $scriptPath) -Force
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
    Test-Path -LiteralPath 'TestDrive:\state\dotfiles\gpg-agent.conf.sha256' | Should -BeTrue
  }

  It 'does not reload the agent when gpg-agent.conf matches the recorded checksum' {
    $conf = New-GpgConfFixture
    $sum = (Get-FileHash -Algorithm SHA256 -LiteralPath $conf).Hash
    $null = New-Item -ItemType Directory -Path 'TestDrive:\state\dotfiles' -Force
    Set-Content -LiteralPath 'TestDrive:\state\dotfiles\gpg-agent.conf.sha256' -Value $sum -NoNewline
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
  }

  It 'reloads the agent when gpg-agent.conf differs from the recorded checksum' {
    $null = New-GpgConfFixture
    $null = New-Item -ItemType Directory -Path 'TestDrive:\state\dotfiles' -Force
    Set-Content -LiteralPath 'TestDrive:\state\dotfiles\gpg-agent.conf.sha256' -Value 'STALE' -NoNewline
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
  }

  It 'skips the reload and leaves the record alone when gpg-agent.conf is missing' {
    $null = New-Item -ItemType Directory -Path 'TestDrive:\state\dotfiles' -Force
    Set-Content -LiteralPath 'TestDrive:\state\dotfiles\gpg-agent.conf.sha256' -Value 'STALE' -NoNewline
    Set-GpgAgentMock

    . $script:Subject

    $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
    Get-Content -LiteralPath 'TestDrive:\state\dotfiles\gpg-agent.conf.sha256' -Raw | Should -Be 'STALE'
  }

  It 'skips the check without an error when the configuration path is a directory' {
    $dir = if ($env:OS -eq 'Windows_NT') { 'TestDrive:\appdata\gnupg\gpg-agent.conf' } else { 'TestDrive:\home\.gnupg\gpg-agent.conf' }
    $null = New-Item -ItemType Directory -Path $dir -Force
    Set-GpgAgentMock

    { . $script:Subject } | Should -Not -Throw
    $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
  }
}
