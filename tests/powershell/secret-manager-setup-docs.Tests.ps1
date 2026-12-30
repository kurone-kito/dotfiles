# Runs the Windows command that docs/secret-manager-setup.md gives for the local
# secrets directory, against a temporary profile, and checks the real ACLs.

Describe 'secret-manager-setup.md: local secrets directory' -Skip:($IsWindows -eq $false) {

  BeforeAll {
    . (Join-Path $PSScriptRoot 'fixtures/get-file-acl.ps1')
    $doc = Get-Content -Raw -LiteralPath (
      Join-Path $PSScriptRoot '../../docs/secret-manager-setup.md')
    $blocks = @([regex]::Matches($doc,
        '(?ms)^ *```powershell\r?\n(.*?)^ *```') |
        ForEach-Object { $_.Groups[1].Value } |
        Where-Object { $_ -match 'chezmoi\\secrets"' })
    if ($blocks.Count -ne 1) { throw "expected one command block, got $($blocks.Count)" }
    $script:Command = [scriptblock]::Create($blocks[0])
    $script:Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  }

  BeforeEach {
    $script:OriginalUserProfile = $env:USERPROFILE
    $env:USERPROFILE = Join-Path $TestDrive ([Guid]::NewGuid().ToString('N'))
    $script:Dir = Join-Path $env:USERPROFILE '.config\chezmoi\secrets'
    New-Item -ItemType Directory -Path $script:Dir -Force | Out-Null

    # Asserts that the path holds only the current user's inherited entry.
    function script:Test-InheritedUserOnly {
      param([string]$Path)
      $acl = Get-FileAcl -Path $Path
      $acl.Protected | Should -BeFalse
      @($acl.Entries).Count | Should -Be 1
      $acl.Entries[0].Sid | Should -BeExactly $script:Me
      $acl.Entries[0].Mask | Should -Be 0x1F01FF
      $acl.Entries[0].Inherited | Should -BeTrue
    }
  }

  AfterEach {
    $env:USERPROFILE = $script:OriginalUserProfile
  }

  It 'covers an existing directory and everything in it' {
    icacls $script:Dir /grant '*S-1-5-32-545:(OI)(CI)(M)' | Out-Null
    $item = Join-Path $script:Dir 'item'
    New-Item -ItemType Directory -Path $item | Out-Null
    $inherited = Join-Path $script:Dir 'inherited.txt'
    $granted = Join-Path $item 'granted.txt'
    $protected = Join-Path $item 'protected.txt'
    $hidden = Join-Path $script:Dir '.hidden'
    foreach ($file in $inherited, $granted, $protected, $hidden) {
      Set-Content -LiteralPath $file -Value 'dummy'
    }
    (Get-Item -LiteralPath $hidden).Attributes = 'Hidden'
    icacls $granted /grant '*S-1-5-32-545:(R)' | Out-Null
    icacls $hidden /grant '*S-1-5-32-545:(R)' | Out-Null
    icacls $protected /inheritance:r /grant "*${script:Me}:(F)" '*S-1-5-32-545:(R)' | Out-Null

    & $script:Command | Out-Null

    Test-FileAclEntry -Path $script:Dir -Expected @{ $script:Me = 0x1F01FF }
    foreach ($path in $item, $inherited, $granted, $protected, $hidden) {
      Test-InheritedUserOnly -Path $path
    }
  }

  It 'restricts an empty directory without an error' {
    icacls $script:Dir /grant '*S-1-5-32-545:(OI)(CI)(M)' | Out-Null

    & $script:Command | Out-Null

    Test-FileAclEntry -Path $script:Dir -Expected @{ $script:Me = 0x1F01FF }
    $LASTEXITCODE | Should -BeIn @($null, 0)
  }

  It 'leaves the target of a junction inside the directory alone' {
    $outside = Join-Path $env:USERPROFILE 'outside'
    New-Item -ItemType Directory -Path $outside | Out-Null
    $file = Join-Path $outside 'file.txt'
    Set-Content -LiteralPath $file -Value 'dummy'
    icacls $file /grant '*S-1-5-32-545:(R)' | Out-Null
    $junction = Join-Path $script:Dir 'link'
    New-Item -ItemType Junction -Path $junction -Target $outside | Out-Null

    try {
      & $script:Command | Out-Null

      @((Get-FileAcl -Path $file).Entries.Sid) | Should -Contain 'S-1-5-32-545'
    } finally {
      # Windows PowerShell 5.1 can recurse into a junction on removal.
      (Get-Item -LiteralPath $junction).Delete()
    }
  }

  It 'ends with an error when a file cannot be reset' {
    Set-Content -LiteralPath (Join-Path $script:Dir 'a.txt') -Value 'dummy'
    Set-Content -LiteralPath (Join-Path $script:Dir 'b.txt') -Value 'dummy'
    $global:DotfilesTestResets = 0
    function global:icacls {
      $global:DotfilesTestResets++
      $global:LASTEXITCODE = 5
    }

    try {
      { & $script:Command } | Should -Throw 'Not reset: *a.txt, *b.txt'
      $global:DotfilesTestResets | Should -Be 2
    } finally {
      Remove-Item Function:\icacls
      Remove-Variable -Name DotfilesTestResets -Scope Global
    }
  }

  It 'resets nothing when the directory cannot be restricted' {
    Set-Content -LiteralPath (Join-Path $script:Dir 'a.txt') -Value 'dummy'
    Mock New-Object { throw 'denied for the test' } -ParameterFilter {
      $TypeName -eq 'System.Security.AccessControl.DirectorySecurity'
    }
    Mock icacls { }

    { & $script:Command } | Should -Throw 'denied for the test'

    Should -Invoke icacls -Times 0 -Exactly
  }
}
