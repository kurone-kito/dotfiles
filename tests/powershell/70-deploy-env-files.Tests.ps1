# Tests for the .env deployment script (70-deploy-env-files): the attachment
# must reach the target file unchanged, whether or not it ends in a newline.

BeforeDiscovery {
  $script:HasChezmoi = [bool] (Get-Command chezmoi -ErrorAction SilentlyContinue)
}

BeforeAll {
  $script:RepoHome = Join-Path (Join-Path (Join-Path $PSScriptRoot '..') '..') 'home' | Resolve-Path
  $script:Template = Join-Path $script:RepoHome 'run_onchange_after_70-deploy-env-files.ps1.tmpl'
}

Describe '70-deploy-env-files template' {
  It 'keeps the here-string terminator on its own line' {
    # A trim marker after the template call would join the terminator to the
    # last line of an attachment that does not end in a newline.
    Get-Content -Raw $script:Template | Should -Not -Match "-\}\}\r?\n'@"
  }

  # On Windows the "local" manager reads each file through powershell.exe.
  Context 'rendered template' -Skip:(-not $script:HasChezmoi) {
    BeforeEach {
      # The script records each deployed file through a helper under $HOME, so
      # a real $HOME would get these test paths in its deploy state.
      $script:OriginalHome = $HOME
      $script:TestHome = Join-Path $TestDrive 'home'
      New-Item -ItemType Directory -Path $script:TestHome -Force | Out-Null
      Set-Variable -Name HOME -Value $script:TestHome -Scope Global -Force
      $global:DotfilesTestGhqRoot = Join-Path $TestDrive 'ghq'
      function global:mise { 'dotfiles-test-ghq' }
      function global:dotfiles-test-ghq { $global:DotfilesTestGhqRoot }
      # Records what each file holds when its permissions are restricted.
      $global:DotfilesTestSeen = @{}
      $global:DotfilesTestAclFails = $false
      function global:Test-DaclStub {
        param([string]$Path, $Acl)
        $global:DotfilesTestSeen[$Path] = [IO.File]::ReadAllText($Path)
        if ($global:DotfilesTestAclFails) { throw 'refused by the test' }
      }
      # An alias takes precedence over the script's own Set-FileDacl.
      Set-Alias -Name Set-FileDacl -Value Test-DaclStub -Scope Global
      # The script restricts a directory that it creates with icacls.
      function global:icacls { $global:LASTEXITCODE = 0 }
    }

    AfterEach {
      Remove-Variable -Name DotfilesTestSeen, DotfilesTestAclFails -Scope Global `
        -ErrorAction SilentlyContinue
      Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force
      Remove-Item Function:\mise, Function:\dotfiles-test-ghq, Function:\icacls, Function:\Test-DaclStub, Alias:\Set-FileDacl `
        -ErrorAction SilentlyContinue
      Remove-Variable -Name DotfilesTestGhqRoot -Scope Global -ErrorAction SilentlyContinue
    }

    It 'keeps several .env files apart, with and without a final newline' {
      $contents = [ordered]@{
        'a-without' = "A=1`nB=2"
        'b-with'    = "C=3`n"
        'c-without' = 'D=4'
      }
      $secrets = Join-Path $TestDrive 'secrets'
      $deploys = @{}
      foreach ($label in $contents.Keys) {
        $itemDir = Join-Path $secrets $label
        New-Item -ItemType Directory -Path $itemDir -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $itemDir '.env'), $contents[$label])
        $deploys[$label] = @{ repo = "example.com/user/$label"; item = $label }
        New-Item -ItemType Directory -Force `
          -Path (Join-Path $global:DotfilesTestGhqRoot "example.com/user/$label") | Out-Null
      }
      $config = Join-Path $TestDrive 'config.json'
      $data = @{ data = @{
          secret = @{ manager = 'local'; local_dir = $secrets }
          env    = @{ deploy = $deploys }
        } }
      [IO.File]::WriteAllText($config, ($data | ConvertTo-Json -Depth 8))

      $lines = & chezmoi execute-template --file $script:Template `
        --config $config --config-format json `
        --source $script:RepoHome --destination $script:TestHome
      $LASTEXITCODE | Should -Be 0
      $rendered = Join-Path $TestDrive 'rendered.ps1'
      [IO.File]::WriteAllText($rendered, ($lines -join "`n"))

      $output = & $rendered 6>&1 | Out-String

      $output | Should -Match 'env deploy complete\.'
      foreach ($label in $contents.Keys) {
        $path = Join-Path $global:DotfilesTestGhqRoot "example.com/user/$label/.env"
        [IO.File]::ReadAllText($path) | Should -BeExactly $contents[$label]
      }
    }

    It 'restricts the file before it writes the content, and warns when that fails' -Skip:($IsWindows -eq $false) {
      $global:DotfilesTestAclFails = $true
      $secrets = Join-Path $TestDrive 'secrets-order'
      $itemDir = Join-Path $secrets 'order'
      New-Item -ItemType Directory -Path $itemDir -Force | Out-Null
      [IO.File]::WriteAllText((Join-Path $itemDir '.env'), 'NEW=1')
      $project = Join-Path $global:DotfilesTestGhqRoot 'example.com/user/order'
      New-Item -ItemType Directory -Path $project -Force | Out-Null
      $config = Join-Path $TestDrive 'config-order.json'
      $data = @{ data = @{
          secret = @{ manager = 'local'; local_dir = $secrets }
          env    = @{ deploy = @{ order = @{ repo = 'example.com/user/order'; item = 'order' } } }
        } }
      [IO.File]::WriteAllText($config, ($data | ConvertTo-Json -Depth 8))
      $lines = & chezmoi execute-template --file $script:Template `
        --config $config --config-format json `
        --source $script:RepoHome --destination $script:TestHome
      $LASTEXITCODE | Should -Be 0
      $rendered = Join-Path $TestDrive 'rendered-order.ps1'
      [IO.File]::WriteAllText($rendered, ($lines -join "`n"))

      $output = & $rendered 3>&1 6>&1 | Out-String -Width 4096

      $output | Should -Match 'Failed to restrict permissions on'
      @($global:DotfilesTestSeen.Values).Count | Should -Be 1
      @($global:DotfilesTestSeen.Values)[0] | Should -BeExactly ''
      [IO.File]::ReadAllText((Join-Path $project '.env')) | Should -BeExactly 'NEW=1'
    }

    BeforeAll {
      # Renders one "local" entry and runs the script for it.
      function script:Invoke-EnvDeploy([string] $Label) {
        $secrets = Join-Path $TestDrive 'secrets-acl'
        $itemDir = Join-Path $secrets $Label
        New-Item -ItemType Directory -Path $itemDir -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $itemDir '.env'), 'NEW=1')
        New-Item -ItemType Directory -Force `
          -Path (Join-Path $global:DotfilesTestGhqRoot "example.com/user/$Label") | Out-Null
        $config = Join-Path $TestDrive 'config-acl.json'
        $data = @{ data = @{
            secret = @{ manager = 'local'; local_dir = $secrets }
            env    = @{ deploy = @{ $Label = @{ repo = "example.com/user/$Label"; item = $Label } } }
          } }
        [IO.File]::WriteAllText($config, ($data | ConvertTo-Json -Depth 8))
        $lines = & chezmoi execute-template --file $script:Template `
          --config $config --config-format json `
          --source $script:RepoHome --destination $script:TestHome
        $LASTEXITCODE | Should -Be 0
        $rendered = Join-Path $TestDrive 'rendered-acl.ps1'
        [IO.File]::WriteAllText($rendered, ($lines -join "`n"))
        & $rendered 6>&1 | Out-Null
      }
    }

    Context 'with the real icacls' -Skip:($IsWindows -eq $false) {
      BeforeAll {
        . (Join-Path (Join-Path $PSScriptRoot 'fixtures') 'get-file-acl.ps1')
      }

      BeforeEach {
        # The mocks of the enclosing block go, so the script changes real ACLs.
        Remove-Item Function:\icacls, Function:\Test-DaclStub, Alias:\Set-FileDacl
        (Get-Command icacls).CommandType | Should -Be 'Application'
        Get-Command Set-FileDacl -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
      }

      It 'leaves only the current user on a new file' {
        $path = Join-Path $global:DotfilesTestGhqRoot 'example.com/user/acl-new/.env'
        Remove-Item -LiteralPath $path -ErrorAction SilentlyContinue

        Invoke-EnvDeploy 'acl-new'

        [IO.File]::ReadAllText($path) | Should -BeExactly 'NEW=1'
        Test-UserOnlyAcl -Path $path
      }

      It 'removes an explicit entry of another group from an existing file' {
        $path = Join-Path $global:DotfilesTestGhqRoot 'example.com/user/acl-grant/.env'
        New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
        [IO.File]::WriteAllText($path, 'OLD=1')
        # S-1-5-32-545 is the Users group.
        & icacls $path /grant '*S-1-5-32-545:(R)' | Out-Null
        @((Get-FileAcl -Path $path).Entries |
            Where-Object { $_.Sid -eq 'S-1-5-32-545' -and -not $_.Inherited }).Count |
          Should -Be 1

        Invoke-EnvDeploy 'acl-grant'

        [IO.File]::ReadAllText($path) | Should -BeExactly 'NEW=1'
        Test-UserOnlyAcl -Path $path
      }

      It 'deploys a second time without a warning' {
        $path = Join-Path $global:DotfilesTestGhqRoot 'example.com/user/acl-twice/.env'

        Invoke-EnvDeploy 'acl-twice'
        $warnings = @(Invoke-EnvDeploy 'acl-twice' 3>&1 6>&1 |
            Where-Object { $_ -is [System.Management.Automation.WarningRecord] })

        $warnings | Should -BeNullOrEmpty
        [IO.File]::ReadAllText($path) | Should -BeExactly 'NEW=1'
        Test-UserOnlyAcl -Path $path
      }

      It 'removes a grant added to a file it had already restricted' {
        $path = Join-Path $global:DotfilesTestGhqRoot 'example.com/user/acl-again/.env'

        Invoke-EnvDeploy 'acl-again'
        & icacls $path /grant '*S-1-5-32-545:(R)' | Out-Null
        $warnings = @(Invoke-EnvDeploy 'acl-again' 3>&1 6>&1 |
            Where-Object { $_ -is [System.Management.Automation.WarningRecord] })

        $warnings | Should -BeNullOrEmpty
        Test-UserOnlyAcl -Path $path
      }

      It 'removes inherited entries from an existing file' {
        $path = Join-Path $global:DotfilesTestGhqRoot 'example.com/user/acl-inherited/.env'
        $dir = Split-Path -Parent $path
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        & icacls $dir /grant '*S-1-5-32-545:(OI)(CI)(R)' | Out-Null
        [IO.File]::WriteAllText($path, 'OLD=1')
        @((Get-FileAcl -Path $path).Entries |
            Where-Object { $_.Sid -eq 'S-1-5-32-545' -and $_.Inherited }).Count |
          Should -BeGreaterThan 0

        Invoke-EnvDeploy 'acl-inherited'

        [IO.File]::ReadAllText($path) | Should -BeExactly 'NEW=1'
        Test-UserOnlyAcl -Path $path
      }
    }
  }
}
