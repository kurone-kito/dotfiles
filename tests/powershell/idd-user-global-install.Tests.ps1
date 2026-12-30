# Tests for the install of the user-global IDD payload on Windows (#787): the
# shared script scripts/install-idd-skill-user-global.mjs, the PowerShell
# wrapper that chezmoi runs, and the Claude Code entry that chezmoi renders.
# tests/bash/install-idd-skill-user-global.bats covers the script in full. This
# file covers what differs on Windows: native paths, USERPROFILE and junctions.
# Most cases also run on other systems.
#
# Every case runs in a home below TestDrive, with a small fake upstream
# repository whose installer only records that it ran, so nothing needs the
# network. On Windows the script needs the right to create directory symbolic
# links (Developer Mode or an elevated shell), and so do the cases that install.

BeforeDiscovery {
  $script:OnWindows = $env:OS -eq 'Windows_NT'
  $script:HasChezmoi = [bool] (Get-Command chezmoi -ErrorAction SilentlyContinue)
}

BeforeAll {
  $script:OnWindows = $env:OS -eq 'Windows_NT'
  $script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
  $script:Installer = Join-Path $script:RepoRoot 'scripts/install-idd-skill-user-global.mjs'
  $script:PwshExe = (Get-Process -Id $PID).Path
  # The real executable, because a shim needs the home that the cases replace.
  $script:NodeExe = & node -p process.execPath

  # The environment that a case changes, or that would reach the script or Git
  # from the caller. AfterAll restores it.
  $callerOnly = @(
    'XDG_DATA_HOME', 'CODEX_HOME', 'FAKE_REFUSE'
    'GIT_DIR', 'GIT_WORK_TREE', 'GIT_COMMON_DIR', 'GIT_INDEX_FILE', 'GIT_PREFIX'
    'GIT_OBJECT_DIRECTORY', 'GIT_ALTERNATE_OBJECT_DIRECTORIES', 'GIT_NAMESPACE'
  )
  $script:SavedEnv = @{}
  foreach ($name in $callerOnly + @('HOME', 'USERPROFILE', 'PATH', 'CHEZMOI_SOURCE_DIR', 'GIT_CONFIG_GLOBAL', 'GIT_CONFIG_NOSYSTEM')) {
    $script:SavedEnv[$name] = [Environment]::GetEnvironmentVariable($name)
  }
  $callerOnly | ForEach-Object { Remove-Item -LiteralPath "Env:$_" -ErrorAction SilentlyContinue }

  # Write a text file without a BOM, creating its directories.
  function script:Write-File([string] $Path, [string] $Text) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $Path) -Force | Out-Null
    [IO.File]::WriteAllText($Path, $Text)
  }

  function script:Read-File([string] $Path) { [IO.File]::ReadAllText($Path) }

  # The path of $Name, with slashes in it, below the home of the case.
  function script:Get-HomePath([string] $Name) {
    [IO.Path]::Combine([string[]] (@($script:TestHome) + $Name.Split('/')))
  }

  # Run a program. Windows PowerShell 5.1 makes an error record of each stderr
  # line under 2>&1, so take the text of every item.
  function script:Invoke-Program([string] $Program, [string[]] $Arguments) {
    $ErrorActionPreference = 'Continue'
    $lines = @(& $Program @Arguments 2>&1 | ForEach-Object { "$_" })
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $lines -join "`n" }
  }

  function script:Invoke-Install([string[]] $Arguments = @()) {
    Invoke-Program $script:NodeExe (@($script:Installer, '--source', $script:SourceUrl, '--pin', $script:PinFile) + $Arguments)
  }

  # The one timestamped directory of this case's moved paths.
  function script:Get-AsideDir {
    $dirs = @(Get-ChildItem -LiteralPath (Get-HomePath '.local/state/dotfiles/idd-skill-aside') -Directory)
    $dirs.Count | Should -Be 1
    $dirs[0].FullName
  }

  # Write a receipt that owns the current link and each file given.
  function script:Write-Receipt([string[]] $Files) {
    $root = Get-HomePath '.local/share/idd-skill'
    $entries = @(@{ kind = 'link'; path = (Join-Path $root 'current'); target = (Join-Path $root '1.0.0') })
    foreach ($file in $Files) {
      $entries += @{ kind = 'file'; path = $file; sha256 = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant() }
    }
    Write-File (Join-Path $root 'receipt.json') (@{ version = 1; entries = $entries } | ConvertTo-Json -Depth 4)
  }

  # The fake upstream repository, and the pin that names it. No Git
  # configuration of the operator takes part.
  Write-File (Join-Path $TestDrive 'gitconfig') "[user]`n`tname = t`n`temail = t@example.com`n"
  $env:GIT_CONFIG_GLOBAL = Join-Path $TestDrive 'gitconfig'
  $env:GIT_CONFIG_NOSYSTEM = '1'
  $upstream = Join-Path $TestDrive 'upstream'
  Write-File (Join-Path $upstream 'package.json') '{ "version": "9.9.9", "type": "module" }'
  Write-File (Join-Path $upstream 'scripts/idd-onboard.mjs') @'
import { appendFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';
const args = process.argv.slice(2);
const home = process.env.HOME;
appendFileSync(join(home, 'calls'), `${args.join(' ')}\n`);
if (args.includes('--install-user-global')) {
  if (process.env.FAKE_REFUSE) {
    console.error('idd-onboard: refuse: fake refusal');
    process.exit(1);
  }
  mkdirSync(join(home, '.local', 'share', 'idd-skill', '9.9.9'), { recursive: true });
}
if (args.includes('inspect')) {
  console.log(JSON.stringify({ verdict: 'coherent-candidate', recovery: 'none' }));
}
'@
  & git -C $upstream init --quiet
  & git -C $upstream add --all
  & git -C $upstream commit --quiet -m fake
  & git -C $upstream tag -a v9.9.9 -m fake
  $script:PinFile = Join-Path $TestDrive 'pin.json'
  Write-File $script:PinFile (@{
      release = '9.9.9'
      upstream = @{
        tag = 'v9.9.9'
        tagObject = "$(& git -C $upstream rev-parse v9.9.9)"
        commit = "$(& git -C $upstream rev-parse HEAD)"
      }
    } | ConvertTo-Json)
  # file:///C:/... on Windows, file:///tmp/... elsewhere.
  $script:SourceUrl = 'file:///' + $upstream.Replace('\', '/').TrimStart('/')
}

AfterAll {
  # Git writes its objects read-only, and Pester cannot remove such a file from
  # TestDrive on Windows.
  Get-ChildItem -LiteralPath (Join-Path $TestDrive 'upstream') -Recurse -Force -File |
    ForEach-Object { $_.IsReadOnly = $false }
  foreach ($name in $script:SavedEnv.Keys) {
    if ($null -eq $script:SavedEnv[$name]) {
      Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue
    } else {
      Set-Item -LiteralPath "Env:$name" -Value $script:SavedEnv[$name]
    }
  }
}

Describe 'install-idd-skill-user-global.mjs' {
  BeforeEach {
    # A new home for each case, because TestDrive lasts for the whole block.
    $script:TestHome = Join-Path $TestDrive ('home-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $script:TestHome | Out-Null
    $env:HOME = $script:TestHome
    $env:USERPROFILE = $script:TestHome
    $script:Skill = Get-HomePath '.claude/skills/issue-authoring/SKILL.md'
    $script:Calls = Get-HomePath 'calls'
    $script:AsideRoot = Get-HomePath '.local/state/dotfiles/idd-skill-aside'
  }

  AfterEach {
    Remove-Item -LiteralPath 'Env:FAKE_REFUSE' -ErrorAction SilentlyContinue
  }

  It 'a dry run lists the moves and changes nothing' {
    Write-File $script:Skill 'copy'

    $result = Invoke-Install '--dry-run'

    $result.ExitCode | Should -Be 0 -Because $result.Output
    $result.Output | Should -BeLike "*would move aside $(Get-HomePath '.claude/skills/issue-authoring')*"
    $result.Output | Should -BeLike '*would install idd-skill 9.9.9*'
    Read-File $script:Skill | Should -BeExactly 'copy'
    $script:AsideRoot | Should -Not -Exist
    $script:Calls | Should -Not -Exist
  }

  It 'moves copies without a receipt aside with their bytes, and nothing else' {
    Write-File (Get-HomePath '.local/share/idd-skill/0.18.0/payload') 'payload'
    Write-File $script:Skill 'edited'
    Write-File (Get-HomePath '.claude/skills/other/SKILL.md') 'other'
    Write-File (Get-HomePath '.claude/CLAUDE.md') 'entry'

    $result = Invoke-Install

    $result.ExitCode | Should -Be 0 -Because $result.Output
    $result.Output | Should -BeLike '*installed 9.9.9*'
    $aside = Get-AsideDir
    Read-File (Join-Path $aside '.local/share/idd-skill/0.18.0/payload') | Should -BeExactly 'payload'
    Read-File (Join-Path $aside '.claude/skills/issue-authoring/SKILL.md') | Should -BeExactly 'edited'
    Get-HomePath '.claude/skills/issue-authoring' | Should -Not -Exist
    Read-File (Get-HomePath '.claude/skills/other/SKILL.md') | Should -BeExactly 'other'
    Read-File (Get-HomePath '.claude/CLAUDE.md') | Should -BeExactly 'entry'
    # Prepare, install and inspect ran in this order, and no session was bound.
    $calls = @((Read-File $script:Calls).Trim() -split "`n")
    $calls.Count | Should -Be 3
    $calls[0] | Should -BeLike '*--distribution prepare --source *'
    $calls[1] | Should -BeExactly '--install-user-global --harness claude,codex'
    $calls[2] | Should -BeLike '*--distribution inspect'
  }

  It 'keeps what the receipt owns, and moves a directory with an unlisted file' {
    $other = Get-HomePath '.agents/skills/issue-authoring/SKILL.md'
    Write-File $script:Skill 'owned'
    Write-File $other 'owned'
    Write-Receipt $script:Skill, $other
    Write-File (Get-HomePath '.agents/skills/issue-authoring/references/contract.md') 'unlisted'

    $result = Invoke-Install

    $result.ExitCode | Should -Be 0 -Because $result.Output
    Read-File $script:Skill | Should -BeExactly 'owned'
    Get-HomePath '.local/share/idd-skill/receipt.json' | Should -Exist
    $aside = Get-AsideDir
    Read-File (Join-Path $aside '.agents/skills/issue-authoring/references/contract.md') | Should -BeExactly 'unlisted'
    Join-Path $aside '.claude' | Should -Not -Exist
  }

  It 'puts the moved paths back when the installer refuses' {
    $payload = Get-HomePath '.local/share/idd-skill/0.18.0/payload'
    Write-File $payload 'payload'
    Write-File $script:Skill 'copy'
    $env:FAKE_REFUSE = '1'

    $result = Invoke-Install

    $result.ExitCode | Should -Be 1
    $result.Output | Should -BeLike '*fake refusal*'
    Read-File $payload | Should -BeExactly 'payload'
    Read-File $script:Skill | Should -BeExactly 'copy'
  }

  It 'refuses a junction at <_>, and leaves it in place' -ForEach @(
    '.local/share/idd-skill'
    '.claude/skills/issue-authoring'
    '.agents'
  ) -Skip:(-not $script:OnWindows) {
    $target = Join-Path $script:TestHome 'target'
    Write-File (Join-Path $target 'kept') 'kept'
    $link = Get-HomePath $_
    New-Item -ItemType Directory -Path (Split-Path -Parent $link) -Force | Out-Null
    New-Item -ItemType Junction -Path $link -Target $target | Out-Null
    try {
      $result = Invoke-Install

      $result.ExitCode | Should -Be 1
      $result.Output | Should -BeLike "*$link is a link*"
      (Get-Item -LiteralPath $link -Force).LinkType | Should -Be 'Junction'
      Read-File (Join-Path $target 'kept') | Should -BeExactly 'kept'
      $script:Calls | Should -Not -Exist
    } finally {
      # Deletes the junction only, not its target.
      [IO.Directory]::Delete($link)
    }
  }

  It 'refuses a relative home directory' {
    $env:HOME = 'relative'
    $env:USERPROFILE = 'relative'

    $result = Invoke-Install

    $result.ExitCode | Should -Be 1
    $result.Output | Should -BeLike '*HOME is not a usable directory*'
  }

  It 'installs into USERPROFILE when HOME names another directory' -Skip:(-not $script:OnWindows) {
    $env:HOME = Join-Path $TestDrive 'home-drive'

    $result = Invoke-Install

    $result.ExitCode | Should -Be 0 -Because $result.Output
    $script:Calls | Should -Exist
    $env:HOME | Should -Not -Exist
  }
}

Describe 'the chezmoi side of the install' -Skip:(-not $script:HasChezmoi) {
  BeforeAll {
    $script:TestHome = Join-Path $TestDrive 'rendered-home'
    New-Item -ItemType Directory -Path $script:TestHome | Out-Null
    $env:HOME = $script:TestHome
    $env:USERPROFILE = $script:TestHome
    $script:ConfigFile = Join-Path $TestDrive 'config.json'
    Write-File $script:ConfigFile '{ "data": {} }'

    # Render a template of the repository with an empty configuration.
    function script:Get-Rendered([string] $Template) {
      $source = Join-Path $script:RepoRoot 'home'
      $lines = & chezmoi execute-template --file (Join-Path $source $Template) `
        --config $script:ConfigFile --config-format json `
        --source $source --destination $script:TestHome
      $LASTEXITCODE | Should -Be 0
      $lines -join "`n"
    }

    $script:Wrapper = Join-Path $TestDrive 'wrapper.ps1'
    Write-File $script:Wrapper (Get-Rendered 'run_onchange_after_zz-install-idd-skill.ps1.tmpl')

    # A stand-in for the script, below a path with a quote, a space and a
    # character outside ASCII.
    $source = Join-Path $TestDrive ("it's " + [char] 0x3042 + ' here')
    New-Item -ItemType Directory -Path (Join-Path $source 'home') -Force | Out-Null
    Write-File (Join-Path $source 'scripts/install-idd-skill-user-global.mjs') @'
if (process.argv.includes('--check-node')) process.exit(0);
console.log(`ran with ${process.argv.length - 2} arguments`);
process.exit(7);
'@
    $env:CHEZMOI_SOURCE_DIR = Join-Path $source 'home'
    $script:NodeDir = Split-Path -Parent $script:NodeExe

    # Create a command that prints $Text and exits with $Status. Returns its path.
    function script:New-Command([string] $Dir, [string] $Name, [string] $Text, [int] $Status) {
      $path = Join-Path $Dir $Name
      if ($script:OnWindows) {
        $path = "$path.cmd"
        Write-File $path "@echo off`r`necho $Text`r`nexit /b $Status`r`n"
      } else {
        Write-File $path "#!/bin/sh`necho '$Text'`nexit $Status`n"
        & chmod +x $path
      }
      $path
    }

    function script:Invoke-Wrapper([string] $Path) {
      $env:PATH = $Path
      try {
        Invoke-Program $script:PwshExe @('-NoProfile', '-File', $script:Wrapper)
      } finally {
        $env:PATH = $script:SavedEnv['PATH']
      }
    }
  }

  It 'the wrapper names the pin of the source record' {
    $pin = (Read-File (Join-Path $script:RepoRoot '.github/idd/user-global-source.json') | ConvertFrom-Json).upstream

    @((Read-File $script:Wrapper) -split "`n") |
      Should -Contain "# idd-skill pin: $($pin.tag) $($pin.tagObject) $($pin.commit)"
  }

  It 'the wrapper runs the script and returns its exit status' {
    $result = Invoke-Wrapper $script:NodeDir

    $result.ExitCode | Should -Be 7 -Because $result.Output
    $result.Output | Should -BeLike '*ran with 0 arguments*'
  }

  It 'the wrapper takes the Node.js on PATH when mise has an unsupported one' {
    $bin = Join-Path $TestDrive 'mise-bin'
    $old = New-Command (Join-Path $TestDrive 'old') 'old-node' 'unsupported' 1
    New-Command $bin 'mise' $old 0 | Out-Null

    $result = Invoke-Wrapper ($bin + [IO.Path]::PathSeparator + $script:NodeDir)

    $result.ExitCode | Should -Be 7 -Because $result.Output
    $result.Output | Should -Not -BeLike '*unsupported*'
  }

  It 'the wrapper skips the payload when neither Node.js nor mise exists' {
    $empty = Join-Path $TestDrive 'empty'
    New-Item -ItemType Directory -Path $empty | Out-Null

    $result = Invoke-Wrapper $empty

    $result.ExitCode | Should -Be 0
    $result.Output | Should -BeLike '*skipping the user-global payload*'
  }

  It 'the Claude Code entry has the import of the installer, and one with slashes below it' -Skip:(-not $script:OnWindows) {
    # The installer refuses a block that is not byte-equal to its own, and
    # Claude Code does not load an import path with backslashes.
    $entry = Get-HomePath '.local/share/idd-skill/current/user-global/entry.md'

    $lines = @((Get-Rendered 'dot_claude/CLAUDE.md.tmpl') -split "`r?`n")

    $lines[0..4] | Should -Be @(
      '<!-- idd-skill:user-global:begin -->'
      "@$entry"
      '<!-- idd-skill:user-global:end -->'
      ''
      "@$($entry.Replace('\', '/'))"
    )
  }
}
