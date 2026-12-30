# Tests for the OpenSSH administrator authorized_keys sync helper.
# Exercises: admin elevation helper reuse, source path resolution,
# destination creation, content sync, and the destination ACL, checked with
# the real icacls on a temporary destination.

BeforeAll {
  $script:Subject = Join-Path $PSScriptRoot `
    '../../home/dot_local/bin/executable_sync-openssh-authorized-keys.ps1'
}

Describe 'sync-openssh-authorized-keys' -Skip:($IsWindows -eq $false) {

  BeforeEach {
    $script:OriginalSkip = $env:DOTFILES_TEST_OPENSSH_AUTHORIZED_KEYS_SKIP_MAIN
    $script:OriginalHome = $HOME
    $env:DOTFILES_TEST_OPENSSH_AUTHORIZED_KEYS_SKIP_MAIN = '1'
    Set-Variable -Name HOME -Value 'TestDrive:\home' -Scope Global -Force
    . $script:Subject
  }

  AfterEach {
    $env:DOTFILES_TEST_OPENSSH_AUTHORIZED_KEYS_SKIP_MAIN = $script:OriginalSkip
    Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force

    foreach ($name in @(
      'Test-DotfilesAdminElevation'
      'Get-DotfilesAuthorizedKeysSource'
      'Set-DotfilesAdministratorsAcl'
      'Sync-DotfilesAdministratorsAuthorizedKeys'
    )) {
      Remove-Item "Function:\$name" -ErrorAction SilentlyContinue
    }
  }

  It 'Test-DotfilesAdminElevation returns false for non-elevated session' -Skip:(
    [System.Environment]::OSVersion.Platform -eq [System.PlatformID]::Win32NT -and
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
      [Security.Principal.WindowsBuiltInRole]::Administrator)
  ) {
    Test-DotfilesAdminElevation | Should -BeFalse
  }

  It 'Get-DotfilesAuthorizedKeysSource uses the default per-user path' {
    Get-DotfilesAuthorizedKeysSource |
      Should -Be 'TestDrive:\home\.ssh\authorized_keys'
  }

  It 'Sync-DotfilesAdministratorsAuthorizedKeys throws when the source file is missing' {
    Mock Test-Path { $false } -ParameterFilter {
      $LiteralPath -eq 'TestDrive:\home\.ssh\authorized_keys' -and
      $PathType -eq 'Leaf'
    }

    {
      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath 'TestDrive:\home\.ssh\authorized_keys'
    } | Should -Throw 'Source authorized_keys not found: TestDrive:\home\.ssh\authorized_keys'
  }

  Context 'destination' {

    BeforeAll {
      . (Join-Path $PSScriptRoot 'fixtures/get-file-acl.ps1')
      $script:Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
      # (F) for Administrators and SYSTEM.
      $script:Expected = @{ 'S-1-5-32-544' = 0x1F01FF; 'S-1-5-18' = 0x1F01FF }
      $script:Elevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)

      # Without elevation the synced file is closed to the current user, who
      # still owns it and can grant read access back.
      function script:Read-Synced {
        icacls $script:Destination /grant "*${script:Me}:(R)" | Out-Null
        Get-Content -LiteralPath $script:Destination
      }
    }

    BeforeEach {
      $dir = Join-Path $TestDrive ([Guid]::NewGuid().ToString('N'))
      New-Item -ItemType Directory -Path $dir | Out-Null
      $script:SourcePath = Join-Path $dir 'authorized_keys'
      Set-Content -LiteralPath $script:SourcePath -Value 'ssh-ed25519 AAAA new@test'
      $script:DestinationDir = Join-Path $dir 'ssh'
      $script:Destination = Join-Path $script:DestinationDir 'administrators_authorized_keys'
    }

    It 'creates the directory and a restricted file' {
      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath $script:SourcePath -DestinationPath $script:Destination |
        Should -Be $script:Destination

      Test-FileAclEntry -Path $script:Destination -Expected $script:Expected
      Read-Synced | Should -BeExactly 'ssh-ed25519 AAAA new@test'
    }

    It 'drops an explicit grant to another account' {
      New-Item -ItemType Directory -Path $script:DestinationDir | Out-Null
      Set-Content -LiteralPath $script:Destination -Value 'ssh-rsa OLD a longer line than the new one'
      icacls $script:Destination /grant '*S-1-5-32-545:(M)' | Out-Null

      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath $script:SourcePath -DestinationPath $script:Destination | Out-Null

      Test-FileAclEntry -Path $script:Destination -Expected $script:Expected
      Read-Synced | Should -BeExactly 'ssh-ed25519 AAAA new@test'
    }

    It 'drops inherited entries of other accounts' {
      New-Item -ItemType Directory -Path $script:DestinationDir | Out-Null
      icacls $script:DestinationDir /grant '*S-1-5-32-545:(OI)(CI)(M)' | Out-Null
      Set-Content -LiteralPath $script:Destination -Value 'ssh-rsa OLD'
      @((Get-FileAcl -Path $script:Destination).Entries.Sid) |
        Should -Contain 'S-1-5-32-545'

      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath $script:SourcePath -DestinationPath $script:Destination | Out-Null

      Test-FileAclEntry -Path $script:Destination -Expected $script:Expected
    }

    It 'overwrites a read-only destination' {
      New-Item -ItemType Directory -Path $script:DestinationDir | Out-Null
      Set-Content -LiteralPath $script:Destination -Value 'ssh-rsa OLD'
      (Get-Item -LiteralPath $script:Destination).IsReadOnly = $true

      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath $script:SourcePath -DestinationPath $script:Destination | Out-Null

      Read-Synced | Should -BeExactly 'ssh-ed25519 AAAA new@test'
    }

    It 'restricts the file before the new content goes in' {
      New-Item -ItemType Directory -Path $script:DestinationDir | Out-Null
      Set-Content -LiteralPath $script:Destination -Value 'ssh-rsa OLD'
      $global:DotfilesTestSeen = $null
      # The destination is held open for writing here, so only its size can
      # be read: it must still be the old one.
      $script:OldLength = (Get-Item -LiteralPath $script:Destination).Length
      Mock Set-DotfilesAdministratorsAcl {
        $global:DotfilesTestSeen = (Get-Item -LiteralPath $script:Destination).Length
      }

      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath $script:SourcePath -DestinationPath $script:Destination | Out-Null

      $global:DotfilesTestSeen | Should -Be $script:OldLength
    }

    It 'stops and keeps the old content when the ACL cannot be set' {
      New-Item -ItemType Directory -Path $script:DestinationDir | Out-Null
      Set-Content -LiteralPath $script:Destination -Value 'ssh-rsa OLD'
      Mock Set-DotfilesAdministratorsAcl { throw 'denied for the test' }

      {
        Sync-DotfilesAdministratorsAuthorizedKeys `
          -SourcePath $script:SourcePath -DestinationPath $script:Destination
      } | Should -Throw 'Failed to set permissions on *'

      Get-Content -LiteralPath $script:Destination | Should -BeExactly 'ssh-rsa OLD'
    }

    It 'syncs again over an already restricted file when elevated' {
      if (-not $script:Elevated) {
        Set-ItResult -Skipped -Because 'needs elevation'
        return
      }
      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath $script:SourcePath -DestinationPath $script:Destination | Out-Null
      icacls $script:Destination /grant '*S-1-5-32-545:(M)' | Out-Null
      Set-Content -LiteralPath $script:SourcePath -Value 'ssh-ed25519 BBBB again@test'

      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath $script:SourcePath -DestinationPath $script:Destination | Out-Null

      Test-FileAclEntry -Path $script:Destination -Expected $script:Expected
      Read-Synced | Should -BeExactly 'ssh-ed25519 BBBB again@test'
    }

    It 'stops at an already restricted file without elevation' {
      if ($script:Elevated) {
        Set-ItResult -Skipped -Because 'this session is elevated'
        return
      }
      Sync-DotfilesAdministratorsAuthorizedKeys `
        -SourcePath $script:SourcePath -DestinationPath $script:Destination | Out-Null

      {
        Sync-DotfilesAdministratorsAuthorizedKeys `
          -SourcePath $script:SourcePath -DestinationPath $script:Destination
      } | Should -Throw

      Read-Synced | Should -BeExactly 'ssh-ed25519 AAAA new@test'
    }
  }
}
