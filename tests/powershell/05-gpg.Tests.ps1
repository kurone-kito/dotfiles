# Tests for the PowerShell GPG cache helper wrapper.
# Exercises: alias creation, missing script handling, delegation, and
# gpg-agent config reload at profile load, which runs only when the agent
# configuration changed since the last recorded reload.

BeforeAll {
  $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
  $script:Subject = Join-Path (
    (Join-Path (Join-Path (Join-Path $repoRoot 'home') 'dot_config') 'powershell\conf.d')
  ) '05-gpg.ps1'
}

Describe '05-gpg' {

  BeforeEach {
    $script:OriginalHome = $HOME
    $script:OriginalAppData = $env:APPDATA
    Remove-Item Function:\Invoke-GpgCachePassphrase -ErrorAction SilentlyContinue
    Remove-Item Alias:\gpg-cache -ErrorAction SilentlyContinue
    Set-Variable -Name HOME -Value 'TestDrive:\home' -Scope Global -Force
    $env:APPDATA = 'TestDrive:\appdata'
    Remove-Item -LiteralPath 'TestDrive:\home\.gnupg', 'TestDrive:\home\.local' -Recurse -Force -ErrorAction SilentlyContinue
  }

  AfterEach {
    Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force
    $env:APPDATA = $script:OriginalAppData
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
    New-Item -ItemType Directory -Path 'TestDrive:\home\.gnupg' -Force | Out-Null
    Set-Content -LiteralPath 'TestDrive:\home\.gnupg\gpg-agent.conf' -Value 'default-cache-ttl 86400'
    $script:AgentCalls = [System.Collections.Generic.List[string]]::new()
    function script:gpg-connect-agent {
      $script:AgentCalls.Add(($args -join ' '))
      $global:LASTEXITCODE = 0
    }
    Mock Get-Command {
      [pscustomobject]@{ Name = 'gpg-connect-agent'; CommandType = 'Function' }
    } -ParameterFilter { $Name -eq 'gpg-connect-agent' }

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
    Test-Path -LiteralPath 'TestDrive:\home\.local\state\dotfiles\gpg-agent.conf.sha256' | Should -BeTrue
  }

  It 'does not reload the agent when gpg-agent.conf matches the recorded checksum' {
    New-Item -ItemType Directory -Path 'TestDrive:\home\.gnupg' -Force | Out-Null
    Set-Content -LiteralPath 'TestDrive:\home\.gnupg\gpg-agent.conf' -Value 'default-cache-ttl 86400'
    $sum = (Get-FileHash -Algorithm SHA256 -LiteralPath 'TestDrive:\home\.gnupg\gpg-agent.conf').Hash
    New-Item -ItemType Directory -Path 'TestDrive:\home\.local\state\dotfiles' -Force | Out-Null
    Set-Content -LiteralPath 'TestDrive:\home\.local\state\dotfiles\gpg-agent.conf.sha256' -Value $sum -NoNewline
    $script:AgentCalls = [System.Collections.Generic.List[string]]::new()
    function script:gpg-connect-agent {
      $script:AgentCalls.Add(($args -join ' '))
      $global:LASTEXITCODE = 0
    }
    Mock Get-Command {
      [pscustomobject]@{ Name = 'gpg-connect-agent'; CommandType = 'Function' }
    } -ParameterFilter { $Name -eq 'gpg-connect-agent' }

    . $script:Subject

    $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
  }

  It 'reloads the agent when gpg-agent.conf differs from the recorded checksum' {
    New-Item -ItemType Directory -Path 'TestDrive:\home\.gnupg' -Force | Out-Null
    Set-Content -LiteralPath 'TestDrive:\home\.gnupg\gpg-agent.conf' -Value 'default-cache-ttl 86400'
    New-Item -ItemType Directory -Path 'TestDrive:\home\.local\state\dotfiles' -Force | Out-Null
    Set-Content -LiteralPath 'TestDrive:\home\.local\state\dotfiles\gpg-agent.conf.sha256' -Value 'STALE' -NoNewline
    $script:AgentCalls = [System.Collections.Generic.List[string]]::new()
    function script:gpg-connect-agent {
      $script:AgentCalls.Add(($args -join ' '))
      $global:LASTEXITCODE = 0
    }
    Mock Get-Command {
      [pscustomobject]@{ Name = 'gpg-connect-agent'; CommandType = 'Function' }
    } -ParameterFilter { $Name -eq 'gpg-connect-agent' }

    . $script:Subject

    $script:AgentCalls | Should -Contain 'reloadagent /bye'
  }

  It 'skips the reload and leaves the record alone when gpg-agent.conf is missing' {
    New-Item -ItemType Directory -Path 'TestDrive:\home\.local\state\dotfiles' -Force | Out-Null
    Set-Content -LiteralPath 'TestDrive:\home\.local\state\dotfiles\gpg-agent.conf.sha256' -Value 'STALE' -NoNewline
    $script:AgentCalls = [System.Collections.Generic.List[string]]::new()
    function script:gpg-connect-agent {
      $script:AgentCalls.Add(($args -join ' '))
      $global:LASTEXITCODE = 0
    }
    Mock Get-Command {
      [pscustomobject]@{ Name = 'gpg-connect-agent'; CommandType = 'Function' }
    } -ParameterFilter { $Name -eq 'gpg-connect-agent' }

    . $script:Subject

    $script:AgentCalls | Should -Not -Contain 'reloadagent /bye'
    Get-Content -LiteralPath 'TestDrive:\home\.local\state\dotfiles\gpg-agent.conf.sha256' -Raw | Should -Be 'STALE'
  }
}
