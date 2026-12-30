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

  # Not on Windows: the "local" manager reads the file through powershell.exe
  # there, which adds a newline of its own.
  Context 'rendered template' -Skip:(-not $script:HasChezmoi -or $IsWindows -ne $false) {
    BeforeEach {
      $script:OriginalHome = $HOME
      $script:TestHome = Join-Path $TestDrive 'rendered-home'
      New-Item -ItemType Directory -Path $script:TestHome -Force | Out-Null
      Set-Variable -Name HOME -Value $script:TestHome -Scope Global -Force
      function global:icacls { $global:LASTEXITCODE = 0 }
    }

    AfterEach {
      Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force
      Remove-Item Function:\icacls -ErrorAction SilentlyContinue
    }

    It 'keeps several entries apart, with and without a final newline' {
      $contents = [ordered]@{
        'a-without' = "A=1`nB=2"
        'b-with'    = "C=3`n"
        'c-without' = 'D=4'
      }
      $secrets = Join-Path $TestDrive 'secrets'
      $files = @{}
      foreach ($label in $contents.Keys) {
        $itemDir = Join-Path $secrets $label
        New-Item -ItemType Directory -Path $itemDir -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $itemDir 'content'), $contents[$label])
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

      $output = & $rendered 6>&1 | Out-String

      $output | Should -Match 'secret file deploy complete\.'
      foreach ($label in $contents.Keys) {
        $path = Join-Path (Join-Path $script:TestHome 'deployed') $label
        [IO.File]::ReadAllText($path) | Should -BeExactly $contents[$label]
      }
    }
  }
}
