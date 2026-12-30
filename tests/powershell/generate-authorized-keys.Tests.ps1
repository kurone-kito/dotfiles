# Tests for the PowerShell authorized_keys generator script.
# Exercises: managed-block content generation, preservation of
# foreign out-of-band lines, block replacement, idempotency, and the
# Windows ACL, checked with the real icacls.

BeforeAll {
  $script:Fixture = Join-Path $PSScriptRoot 'fixtures/generate-authorized-keys.ps1'
  $script:BeginMarker = '# >>> chezmoi managed keys >>>'
  $script:EndMarker = '# <<< chezmoi managed keys <<<'

  # PS5.1 does not recognize the utf8NoBOM encoding literal accepted by
  # Set-Content on PS6+, so write test fixtures via .NET directly.
  function script:Set-TestFileUtf8NoBom {
    param(
      [Parameter(Mandatory, ValueFromPipeline)][AllowEmptyString()][string[]]$Value,
      [Parameter(Mandatory)][string]$Path
    )
    begin { $lines = @() }
    process { $lines += $Value }
    end {
      $content = ($lines -join "`n") + "`n"
      [System.IO.File]::WriteAllText($Path, $content, [System.Text.UTF8Encoding]::new($false))
    }
  }
}

Describe 'generate-authorized-keys' {

  BeforeEach {
    $script:OriginalHome = $HOME
    $script:OriginalAuthorizedKeysHome = $env:AUTHORIZED_KEYS_HOME
    $script:HomeDir = 'TestDrive:\home'
    if (Test-Path $script:HomeDir) {
      Remove-Item $script:HomeDir -Recurse -Force
    }
    $env:AUTHORIZED_KEYS_HOME = $script:HomeDir
    Set-Variable -Name HOME -Value $env:AUTHORIZED_KEYS_HOME -Scope Global -Force

    $script:SshDir = New-Item -ItemType Directory -Path (Join-Path $script:HomeDir '.ssh') -Force
    $script:Authorized = Join-Path $script:SshDir.FullName 'authorized_keys'
  }

  AfterEach {
    Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force
    $env:AUTHORIZED_KEYS_HOME = $script:OriginalAuthorizedKeysHome
  }

  It 'creates a managed block from the available public keys' {
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')
    'ssh-ed25519 BBBB secondary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'secondary.pub')

    & $script:Fixture

    $content = Get-Content $script:Authorized
    $content | Should -Contain $script:BeginMarker
    $content | Should -Contain $script:EndMarker
    $content | Should -Contain 'ssh-ed25519 AAAA primary@test'
    $content | Should -Contain 'ssh-ed25519 BBBB secondary@test'
  }

  It 'skips missing public keys and keeps the remaining file content' {
    'ssh-ed25519 BBBB secondary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'secondary.pub')

    & $script:Fixture

    $content = Get-Content $script:Authorized
    $content | Should -Contain 'ssh-ed25519 BBBB secondary@test'
    $content | Should -Not -Contain 'ssh-ed25519 AAAA primary@test'
  }

  It 'creates an authorized_keys file with an empty managed block when no public keys exist' {
    & $script:Fixture

    $script:Authorized | Should -Exist
    $content = Get-Content $script:Authorized
    $content | Should -Contain $script:BeginMarker
    $content | Should -Contain $script:EndMarker
  }

  It 'preserves a foreign line that predates the managed block' {
    'ssh-rsa FOREIGN from-cloud-provider' | Set-TestFileUtf8NoBom -Path $script:Authorized
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')

    & $script:Fixture

    $content = Get-Content $script:Authorized
    $content | Should -Contain 'ssh-rsa FOREIGN from-cloud-provider'
    $content | Should -Contain 'ssh-ed25519 AAAA primary@test'
  }

  It 'does not duplicate a legacy key already present in an unmarked file' {
    @('ssh-ed25519 AAAA primary@test', 'ssh-rsa FOREIGN other-machine') |
      Set-TestFileUtf8NoBom -Path $script:Authorized
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')

    & $script:Fixture

    $content = Get-Content $script:Authorized
    ($content | Where-Object { $_ -eq 'ssh-ed25519 AAAA primary@test' }).Count | Should -Be 1
    $content | Should -Contain 'ssh-rsa FOREIGN other-machine'
  }

  It 'preserves foreign lines on both sides of an existing managed block' {
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')
    & $script:Fixture

    $existing = Get-Content $script:Authorized
    @('ssh-rsa FOREIGN-BEFORE ssh-copy-id') + $existing + @('ssh-rsa FOREIGN-AFTER manually-added') |
      Set-TestFileUtf8NoBom -Path $script:Authorized

    'ssh-ed25519 BBBB secondary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'secondary.pub')
    & $script:Fixture

    $content = Get-Content $script:Authorized
    $content[0] | Should -Be 'ssh-rsa FOREIGN-BEFORE ssh-copy-id'
    $content[-1] | Should -Be 'ssh-rsa FOREIGN-AFTER manually-added'
    $content | Should -Contain 'ssh-ed25519 AAAA primary@test'
    $content | Should -Contain 'ssh-ed25519 BBBB secondary@test'
  }

  It 'removes a key from the managed block when it disappears from config' {
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')
    'ssh-ed25519 BBBB secondary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'secondary.pub')
    & $script:Fixture

    Remove-Item (Join-Path $script:SshDir.FullName 'primary.pub')
    & $script:Fixture

    $content = Get-Content $script:Authorized
    $content | Should -Not -Contain 'ssh-ed25519 AAAA primary@test'
    $content | Should -Contain 'ssh-ed25519 BBBB secondary@test'
  }

  It 'produces no diff when re-run with unchanged keys' {
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')
    & $script:Fixture
    $before = Get-Content $script:Authorized -Raw

    & $script:Fixture
    $after = Get-Content $script:Authorized -Raw

    $after | Should -Be $before
  }

  It 'falls back to append instead of dropping content when the end marker is missing' {
    @('ssh-rsa FOREIGN untouched', $script:BeginMarker, 'ssh-rsa STALE stale-key') |
      Set-TestFileUtf8NoBom -Path $script:Authorized
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')

    $warnings = & $script:Fixture 3>&1 | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }

    $content = Get-Content $script:Authorized
    $content | Should -Contain 'ssh-rsa FOREIGN untouched'
    $content | Should -Contain 'ssh-rsa STALE stale-key'
    $content | Should -Contain 'ssh-ed25519 AAAA primary@test'
    ($warnings.Message -join "`n") | Should -Match 'Malformed managed-key markers'
  }

  It 'updates the most recent valid block in place when markers are duplicated' {
    @(
      $script:BeginMarker, 'ssh-rsa OLD1 old', $script:EndMarker,
      'ssh-rsa FOREIGN between-blocks',
      $script:BeginMarker, 'ssh-rsa OLD2 old', $script:EndMarker
    ) | Set-TestFileUtf8NoBom -Path $script:Authorized
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')

    $warnings = & $script:Fixture 3>&1 | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }

    $content = Get-Content $script:Authorized
    $content | Should -Contain 'ssh-rsa FOREIGN between-blocks'
    $content | Should -Contain 'ssh-ed25519 AAAA primary@test'
    ($warnings.Message -join "`n") | Should -Match 'Malformed managed-key markers'
  }

  It 'does not warn about malformed markers on a normal run' {
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')

    $warnings = & $script:Fixture 3>&1 | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }

    ($warnings.Message -join "`n") | Should -Not -Match 'Malformed managed-key markers'
  }

  It 'hints Windows administrator accounts to re-sync administrators_authorized_keys' {
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')

    $warnings = & $script:Fixture 3>&1 | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }

    ($warnings.Message -join "`n") | Should -Match 'sync-openssh-authorized-keys\.ps1'
  }

  It 'converges on the same block count after repeated runs when the end marker was missing' {
    @('ssh-rsa FOREIGN untouched', $script:BeginMarker, 'ssh-rsa STALE stale-key') |
      Set-TestFileUtf8NoBom -Path $script:Authorized
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')

    & $script:Fixture | Out-Null
    $countAfterRun1 = (Get-Content $script:Authorized | Where-Object { $_ -eq $script:BeginMarker }).Count
    $countAfterRun1 | Should -Be 2

    & $script:Fixture | Out-Null
    $afterRun2 = Get-Content $script:Authorized -Raw

    & $script:Fixture | Out-Null
    $afterRun3 = Get-Content $script:Authorized -Raw
    $countAfterRun3 = (Get-Content $script:Authorized | Where-Object { $_ -eq $script:BeginMarker }).Count

    $countAfterRun3 | Should -Be 2
    $afterRun3 | Should -Be $afterRun2

    $content = Get-Content $script:Authorized
    $content | Should -Contain 'ssh-rsa FOREIGN untouched'
    $content | Should -Contain 'ssh-rsa STALE stale-key'
    $content | Should -Contain 'ssh-ed25519 AAAA primary@test'
  }

  It 'converges on the same block count after repeated runs when markers were duplicated' {
    @(
      $script:BeginMarker, 'ssh-rsa OLD1 old', $script:EndMarker,
      'ssh-rsa FOREIGN between-blocks',
      $script:BeginMarker, 'ssh-rsa OLD2 old', $script:EndMarker
    ) | Set-TestFileUtf8NoBom -Path $script:Authorized
    'ssh-ed25519 AAAA primary@test' |
      Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')

    & $script:Fixture | Out-Null
    & $script:Fixture | Out-Null
    $afterRun2 = Get-Content $script:Authorized -Raw

    & $script:Fixture | Out-Null
    $afterRun3 = Get-Content $script:Authorized -Raw
    $countAfterRun3 = (Get-Content $script:Authorized | Where-Object { $_ -eq $script:BeginMarker }).Count

    $countAfterRun3 | Should -Be 2
    $afterRun3 | Should -Be $afterRun2

    $content = Get-Content $script:Authorized
    $content | Should -Contain 'ssh-rsa OLD1 old'
    $content | Should -Contain 'ssh-rsa FOREIGN between-blocks'
    $content | Should -Contain 'ssh-ed25519 AAAA primary@test'
  }

  Context 'ACL' -Skip:($IsWindows -eq $false) {

    AfterEach {
      Remove-Item Function:\Set-FileDacl -ErrorAction SilentlyContinue
    }

    BeforeAll {
      . (Join-Path $PSScriptRoot 'fixtures/get-file-acl.ps1')
      $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
      # (F) for the current user, (R) for SYSTEM.
      $script:Expected = @{ $me = 0x1F01FF; 'S-1-5-18' = 0x120089 }
    }

    BeforeEach {
      'ssh-ed25519 AAAA primary@test' |
        Set-TestFileUtf8NoBom -Path (Join-Path $script:SshDir.FullName 'primary.pub')
    }

    It 'restricts a new file' {
      & $script:Fixture

      Test-FileAclEntry -Path $script:Authorized -Expected $script:Expected
    }

    It 'drops an explicit grant to another account' {
      'ssh-rsa FOREIGN kept' | Set-TestFileUtf8NoBom -Path $script:Authorized
      icacls $script:Authorized /grant '*S-1-5-32-545:(M)' | Out-Null

      & $script:Fixture

      Test-FileAclEntry -Path $script:Authorized -Expected $script:Expected
      Get-Content $script:Authorized | Should -Contain 'ssh-rsa FOREIGN kept'
    }

    It 'drops inherited entries of other accounts' {
      icacls $script:SshDir.FullName /grant '*S-1-5-32-545:(OI)(CI)(M)' | Out-Null
      'ssh-rsa FOREIGN kept' | Set-TestFileUtf8NoBom -Path $script:Authorized
      @((Get-FileAcl -Path $script:Authorized).Entries.Sid) |
        Should -Contain 'S-1-5-32-545'

      & $script:Fixture

      Test-FileAclEntry -Path $script:Authorized -Expected $script:Expected
    }

    It 'drops a grant added to a file it had already restricted' {
      & $script:Fixture
      icacls $script:Authorized /grant '*S-1-5-32-545:(M)' | Out-Null

      $warnings = & $script:Fixture 3>&1 |
        Where-Object { $_ -is [System.Management.Automation.WarningRecord] }

      Test-FileAclEntry -Path $script:Authorized -Expected $script:Expected
      ($warnings.Message -join "`n") | Should -Not -Match 'Failed to set permissions'
    }

    It 'restricts the file before the new content goes in' {
      'ssh-rsa FOREIGN old' | Set-TestFileUtf8NoBom -Path $script:Authorized
      $global:DotfilesTestSeen = $null
      # The fixture defines its own Set-FileDacl; a mock is an alias, which
      # takes precedence over it.
      function global:Set-FileDacl { param($Path, $Acl) }
      Mock Set-FileDacl {
        $global:DotfilesTestSeen = Get-Content -Raw -LiteralPath $Path
      }

      & $script:Fixture

      $global:DotfilesTestSeen | Should -Be "ssh-rsa FOREIGN old`n"
    }

    It 'warns and still writes the keys when the ACL cannot be set' {
      function global:Set-FileDacl { param($Path, $Acl) }
      Mock Set-FileDacl { throw 'denied for the test' }

      $warnings = & $script:Fixture 3>&1 |
        Where-Object { $_ -is [System.Management.Automation.WarningRecord] }

      ($warnings.Message -join "`n") | Should -Match 'Failed to set permissions'
      Get-Content $script:Authorized | Should -Contain 'ssh-ed25519 AAAA primary@test'
    }
  }
}
