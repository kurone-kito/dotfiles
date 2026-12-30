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

  # Not on Windows: the "local" manager reads the file through powershell.exe
  # there, which adds a newline of its own.
  Context 'rendered template' -Skip:(-not $script:HasChezmoi -or $IsWindows -ne $false) {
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
      function global:icacls { $global:LASTEXITCODE = 0 }
    }

    AfterEach {
      Set-Variable -Name HOME -Value $script:OriginalHome -Scope Global -Force
      Remove-Item Function:\mise, Function:\dotfiles-test-ghq, Function:\icacls `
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
  }
}
