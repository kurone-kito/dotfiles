BeforeDiscovery {
  $script:HasChezmoi = [bool] (Get-Command chezmoi -ErrorAction SilentlyContinue)
}

BeforeAll {
  $script:Fixture = Join-Path (Join-Path $PSScriptRoot 'fixtures') '25-deploy-secret-files.ps1'
  $script:Template = Join-Path (Join-Path (Join-Path (Join-Path $PSScriptRoot '..') '..') 'home') `
    'run_onchange_after_25-deploy-secret-files.ps1.tmpl'
  $script:TemplateContent = Get-Content -Raw $script:Template
}

Describe '25-deploy-secret-files template' {
  Context 'static checks' {
    It 'skips when manager is none' {
      $script:TemplateContent | Should -Match 'eq \$manager "none"'
    }

    It 'validates target has no path traversal' {
      $script:TemplateContent | Should -Match 'contains "\.\."'
    }

    It 'validates target is not absolute' {
      $script:TemplateContent | Should -Match 'hasPrefix "/"'
    }

    It 'restricts file permissions with icacls' {
      $script:TemplateContent | Should -Match 'icacls'
    }

    It 'secures parent directory permissions' {
      $script:TemplateContent | Should -Match 'icacls \$targetDir'
    }

    It 'keeps the here-string terminator on its own line' {
      # A trim marker after the template call would join the terminator to
      # the last line of an attachment that does not end in a newline.
      $script:TemplateContent | Should -Not -Match "-\}\}\r?\n'@"
    }

    It 'wires Record-State for each secret file write' {
      $script:TemplateContent | Should -Match "Record-State -Category 'secretFile'"
    }

    It 'guards Record-State when the helper is absent' {
      $script:TemplateContent | Should -Match 'if \(-not \(Test-Path \$deployState\)\) \{ return \}'
    }
  }

  Context 'fixture deployment' -Skip:($IsWindows -eq $false) {
    BeforeEach {
      $env:DOTFILES_TEST_HOME = Join-Path $TestDrive 'home'
      New-Item -ItemType Directory -Path $env:DOTFILES_TEST_HOME -Force | Out-Null
    }

    AfterEach {
      $env:DOTFILES_TEST_HOME = $null
    }

    It 'deploys .aws/credentials with correct content' {
      & $script:Fixture
      $path = Join-Path (Join-Path $env:DOTFILES_TEST_HOME '.aws') 'credentials'
      $path | Should -Exist
      $content = Get-Content -Raw $path
      $content | Should -Match 'aws_access_key_id = AKIAEXAMPLE'
    }

    It 'deploys .docker/config.json with correct content' {
      & $script:Fixture
      $path = Join-Path (Join-Path $env:DOTFILES_TEST_HOME '.docker') 'config.json'
      $path | Should -Exist
      $content = Get-Content -Raw $path
      $content | Should -Match '"auths"'
    }

    It 'keeps the final newline of the attachment and adds no other' {
      & $script:Fixture
      $path = Join-Path (Join-Path $env:DOTFILES_TEST_HOME '.docker') 'config.json'
      $content = Get-Content -Raw $path
      $content | Should -BeExactly (
        '{"auths":{"registry.example.com":{"auth":"dXNlcjpwYXNz"}}}' + "`n")
    }

    It 'outputs deployment status for each entry' {
      $output = & $script:Fixture 6>&1 | Out-String
      $output | Should -Match '==> aws-credentials:'
      $output | Should -Match '==> docker-auth:'
      $output | Should -Match 'secret file deploy complete\.'
    }
  }

  # On Windows the "local" manager reads each file through powershell.exe.
  Context 'rendered template' -Skip:(-not $script:HasChezmoi) {
    BeforeEach {
      $script:OriginalHome = $HOME
      $script:TestHome = Join-Path $TestDrive 'rendered-home'
      New-Item -ItemType Directory -Path $script:TestHome -Force | Out-Null
      Set-Variable -Name HOME -Value $script:TestHome -Scope Global -Force
      # Records each call on a file, with what the file holds at that moment.
      $global:DotfilesTestCalls = @()
      $global:DotfilesTestAclStatus = 0
      $global:DotfilesTestAclFailOn = ''
      function global:icacls {
        if (Test-Path -LiteralPath $args[0] -PathType Leaf) {
          $global:DotfilesTestCalls += [pscustomobject]@{
            Path    = $args[0]
            Switch  = "$($args[1])"
            Content = [IO.File]::ReadAllText($args[0])
          }
        }
        $global:LASTEXITCODE = if ($global:DotfilesTestAclFailOn -in '', "$($args[1])") {
          $global:DotfilesTestAclStatus
        } else { 0 }
      }
    }

    AfterEach {
      Remove-Variable -Name DotfilesTestCalls, DotfilesTestAclStatus, DotfilesTestAclFailOn -Scope Global `
        -ErrorAction SilentlyContinue
      Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force
      Remove-Item Function:\icacls -ErrorAction SilentlyContinue
    }

    BeforeAll {
      # Renders the template with one "local" entry for each content.
      function script:New-RenderedScript([System.Collections.IDictionary] $Contents) {
        $secrets = Join-Path $TestDrive 'secrets'
        $files = @{}
        foreach ($label in $Contents.Keys) {
          $itemDir = Join-Path $secrets $label
          New-Item -ItemType Directory -Path $itemDir -Force | Out-Null
          [IO.File]::WriteAllText((Join-Path $itemDir 'content'), $Contents[$label])
          $files[$label] = @{ item = $label; target = "deployed/$label"; attachment = 'content' }
        }
        $config = Join-Path $TestDrive 'config.json'
        $data = @{ data = @{ secret = @{ manager = 'local'; local_dir = $secrets; files = $files } } }
        [IO.File]::WriteAllText($config, ($data | ConvertTo-Json -Depth 8))

        $lines = & chezmoi execute-template --file $script:Template `
          --config $config --config-format json `
          --source (Split-Path -Parent $script:Template) --destination $script:TestHome
        $LASTEXITCODE | Should -Be 0
        $rendered = Join-Path $TestDrive 'rendered.ps1'
        [IO.File]::WriteAllText($rendered, ($lines -join "`n"))
        $rendered
      }
    }

    It 'keeps several entries apart, with and without a final newline' {
      $contents = [ordered]@{
        'a-without' = "A=1`nB=2"
        'b-with'    = "C=3`n"
        'c-without' = 'D=4'
      }
      $rendered = New-RenderedScript $contents

      $output = & $rendered 6>&1 | Out-String

      $output | Should -Match 'secret file deploy complete\.'
      foreach ($label in $contents.Keys) {
        $path = Join-Path (Join-Path $script:TestHome 'deployed') $label
        [IO.File]::ReadAllText($path) | Should -BeExactly $contents[$label]
      }
    }

    It 'resets and restricts an emptied file before it writes the content' {
      $deployed = Join-Path $script:TestHome 'deployed'
      New-Item -ItemType Directory -Path $deployed -Force | Out-Null
      Remove-Item -LiteralPath (Join-Path $deployed 'fresh') -ErrorAction SilentlyContinue
      [IO.File]::WriteAllText((Join-Path $deployed 'existing'), 'OLD=1')
      $rendered = New-RenderedScript ([ordered]@{ existing = 'NEW=1'; fresh = 'NEW=1' })

      & $rendered 6>&1 | Out-Null

      foreach ($label in 'existing', 'fresh') {
        $calls = @($global:DotfilesTestCalls |
            Where-Object { (Split-Path -Leaf $_.Path) -eq $label })
        $calls.Switch | Should -Be '/reset', '/inheritance:r'
        $calls[0].Content | Should -BeExactly ''
        $calls[1].Content | Should -BeExactly ''
      }
    }

    It 'warns and still writes when <Name> fails' -TestCases @(
      @{ Name = 'every icacls call'; FailOn = '' }
      @{ Name = 'only the reset'; FailOn = '/reset' }
      @{ Name = 'only the grant'; FailOn = '/inheritance:r' }
    ) {
      param($FailOn)

      $global:DotfilesTestAclStatus = 5
      $global:DotfilesTestAclFailOn = $FailOn
      $rendered = New-RenderedScript ([ordered]@{ denied = 'A=1' })

      $output = & $rendered 3>&1 6>&1 | Out-String -Width 4096

      $output | Should -Match 'Failed to restrict permissions on .*denied'
      [IO.File]::ReadAllText((Join-Path (Join-Path $script:TestHome 'deployed') 'denied')) |
        Should -BeExactly 'A=1'
    }

    Context 'with the real icacls' -Skip:($IsWindows -eq $false) {
      BeforeAll {
        . (Join-Path (Join-Path $PSScriptRoot 'fixtures') 'get-file-acl.ps1')
      }

      BeforeEach {
        # The mock of the enclosing block goes, so the script runs icacls.exe.
        Remove-Item Function:\icacls
        (Get-Command icacls).CommandType | Should -Be 'Application'
      }

      It 'leaves only the current user on a new file' {
        $path = Join-Path (Join-Path $script:TestHome 'deployed') 'acl-new'
        Remove-Item -LiteralPath $path -ErrorAction SilentlyContinue

        $rendered = New-RenderedScript @{ 'acl-new' = 'NEW=1' }
        & $rendered 6>&1 | Out-Null

        [IO.File]::ReadAllText($path) | Should -BeExactly 'NEW=1'
        Test-UserOnlyAcl -Path $path
      }

      It 'removes an explicit entry of another group from an existing file' {
        $path = Join-Path (Join-Path $script:TestHome 'deployed') 'acl-grant'
        New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
        [IO.File]::WriteAllText($path, 'OLD=1')
        # S-1-5-32-545 is the Users group.
        & icacls $path /grant '*S-1-5-32-545:(R)' | Out-Null
        @((Get-FileAcl -Path $path).Entries |
            Where-Object { $_.Sid -eq 'S-1-5-32-545' -and -not $_.Inherited }).Count |
          Should -Be 1

        $rendered = New-RenderedScript @{ 'acl-grant' = 'NEW=1' }
        & $rendered 6>&1 | Out-Null

        [IO.File]::ReadAllText($path) | Should -BeExactly 'NEW=1'
        Test-UserOnlyAcl -Path $path
      }

      It 'removes inherited entries from an existing file' {
        $path = Join-Path (Join-Path $script:TestHome 'deployed') 'acl-inherited'
        $dir = Split-Path -Parent $path
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        & icacls $dir /grant '*S-1-5-32-545:(OI)(CI)(R)' | Out-Null
        [IO.File]::WriteAllText($path, 'OLD=1')
        @((Get-FileAcl -Path $path).Entries |
            Where-Object { $_.Sid -eq 'S-1-5-32-545' -and $_.Inherited }).Count |
          Should -BeGreaterThan 0

        $rendered = New-RenderedScript @{ 'acl-inherited' = 'NEW=1' }
        & $rendered 6>&1 | Out-Null

        [IO.File]::ReadAllText($path) | Should -BeExactly 'NEW=1'
        Test-UserOnlyAcl -Path $path
      }
    }
  }
}
