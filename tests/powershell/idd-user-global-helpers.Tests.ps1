# Tests for the PowerShell twins of the user-global IDD activation helper
# wrappers (dotfiles issue #676). Each case runs a twin in a child pwsh
# whose PATH holds neither npx nor node, so the fail-loud guard answers
# without any network access. Argument forwarding and the upstream JSON
# output need npx; the bats runtime cases cover those on Linux.

BeforeDiscovery {
  $script:Twins = @(
    'executable_idd-activation.ps1'
    'executable_idd-effective-config.ps1'
    'executable_idd-onboard.ps1'
  )
}

BeforeAll {
  $script:BinDir = Join-Path $PSScriptRoot '../../home/dot_local/bin'
  $script:PwshExe = (Get-Process -Id $PID).Path
  $script:UpstreamCommit = 'b14123a12aef46366d59e7569b222c89170efbbf'
  # The twins for the run phase. The BeforeDiscovery list is not a reliable run-time value.
  $script:Twins = @('executable_idd-activation.ps1', 'executable_idd-effective-config.ps1', 'executable_idd-onboard.ps1')
  # The Node.js floor witnesses: kind<TAB>version<TAB>clause, comment lines start with #.
  $script:FloorRows = @(Get-Content -LiteralPath (Join-Path $PSScriptRoot '../bash/fixtures/idd-node-floor.tsv') |
    Where-Object { $_ -notmatch '^#' } |
    ForEach-Object { $f = $_ -split "`t"; [pscustomobject]@{ Kind = $f[0]; Version = $f[1]; Clause = $f[2] } })
  $script:FloorVersions = @($script:FloorRows | Where-Object Kind -eq 'floor' | ForEach-Object Version)
  $script:AcceptVersions = @($script:FloorRows | Where-Object Kind -eq 'accept' | ForEach-Object Version)
  $script:RejectVersions = @($script:FloorRows | Where-Object Kind -eq 'reject' | ForEach-Object Version)
  # The floor message: each floor value gets +, joined as "a+, b+, or c+".
  $script:FloorParts = @($script:FloorVersions | ForEach-Object { "$_+" })
  $script:FloorMessage = (($script:FloorParts[0..($script:FloorParts.Count - 2)]) -join ', ') + ', or ' + $script:FloorParts[-1]
}

Describe 'user-global IDD activation helper twins' {
  It '<_> invokes the v0.21.0 release commit' -ForEach $script:Twins {
    $helper = ($_ -replace '^executable_', '') -replace '\.ps1$', ''
    $wrapper = Join-Path $script:BinDir $_
    $invocationLines = @(Get-Content -LiteralPath $wrapper | Where-Object { $_ -match '^\s*& npx --yes --package ' } | ForEach-Object Trim)
    $invocationLines.Count | Should -Be 1
    $expectedInvocation = "& npx --yes --package 'https://codeload.github.com/kurone-kito/idd-skill/tar.gz/$script:UpstreamCommit' $helper @args"
    $invocationLines[0] | Should -BeExactly $expectedInvocation
  }

  It '<_> exits 1 with a message when npx is not on PATH' -ForEach $script:Twins {
    $wrapper = Join-Path $script:BinDir $_
    $emptyDir = Join-Path ([IO.Path]::GetTempPath()) ('idd-no-npx-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $emptyDir -Force | Out-Null
    $originalPath = $env:PATH
    $originalPreference = $ErrorActionPreference
    try {
      # Windows PowerShell 5.1 turns a native command's stderr into a
      # terminating error under 2>&1 when the preference is Stop, which
      # would throw before the exit code is read. Run the child with Continue.
      $ErrorActionPreference = 'Continue'
      $env:PATH = $emptyDir
      $output = & $script:PwshExe -NoProfile -File $wrapper 2>&1
      $exitCode = $LASTEXITCODE
    } finally {
      $env:PATH = $originalPath
      $ErrorActionPreference = $originalPreference
      Remove-Item -LiteralPath $emptyDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    $exitCode | Should -Be 1
    ($output | Out-String) | Should -Match 'npx is required'
  }

  It '<_> fails loudly when Node.js is below the upstream floor' -ForEach $script:Twins {
    $wrapper = Join-Path $script:BinDir $_
    $fakeDir = Join-Path ([IO.Path]::GetTempPath()) ('idd-old-node-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $fakeDir -Force | Out-Null
    # A fake npx passes the first guard. A fake node fails the floor probe,
    # so only the Node.js floor guard can answer.
    if ($env:OS -eq 'Windows_NT') {
      Set-Content -LiteralPath (Join-Path $fakeDir 'node.cmd') -Value "@exit /b 1`r`n" -Encoding ASCII
      Set-Content -LiteralPath (Join-Path $fakeDir 'npx.cmd') -Value "@exit /b 0`r`n" -Encoding ASCII
    } else {
      Set-Content -LiteralPath (Join-Path $fakeDir 'node') -Value "#!/bin/sh`nexit 1`n" -Encoding ASCII
      Set-Content -LiteralPath (Join-Path $fakeDir 'npx') -Value "#!/bin/sh`nexit 0`n" -Encoding ASCII
      & chmod +x (Join-Path $fakeDir 'node') (Join-Path $fakeDir 'npx')
    }
    $originalPath = $env:PATH
    $originalPreference = $ErrorActionPreference
    try {
      $ErrorActionPreference = 'Continue'
      $env:PATH = $fakeDir
      $output = & $script:PwshExe -NoProfile -File $wrapper 2>&1
      $exitCode = $LASTEXITCODE
    } finally {
      $env:PATH = $originalPath
      $ErrorActionPreference = $originalPreference
      Remove-Item -LiteralPath $fakeDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    $exitCode | Should -Be 1
    ($output | Out-String) | Should -Match ([regex]::Escape("needs Node.js $($script:FloorMessage)"))
  }

  It '<_> forwards helper arguments to npx and returns its exit status' -ForEach $script:Twins {
    $helper = ($_ -replace '^executable_', '') -replace '\.ps1$', ''
    $wrapper = Join-Path $script:BinDir $_
    $fakeDir = Join-Path ([IO.Path]::GetTempPath()) ('idd-fake-npx-' + [guid]::NewGuid().ToString('N'))
    $captureFile = Join-Path $fakeDir 'args.txt'
    New-Item -ItemType Directory -Path $fakeDir -Force | Out-Null
    if ($env:OS -eq 'Windows_NT') {
      $fakeNpx = @(
        '@echo off'
        '>"%IDD_TEST_NPX_ARGS%" echo %*'
        'exit /b 23'
      ) -join "`r`n"
      Set-Content -LiteralPath (Join-Path $fakeDir 'npx.cmd') -Value $fakeNpx -Encoding ASCII
      # npm installs these two next to npx.cmd, and neither must run: a shell
      # script, and an npx.ps1 that loses the arguments of the twin.
      Set-Content -LiteralPath (Join-Path $fakeDir 'npx') -Value "#!/bin/sh`nexit 97`n" -Encoding ASCII
      Set-Content -LiteralPath (Join-Path $fakeDir 'npx.ps1') -Value 'exit 98' -Encoding ASCII
      Set-Content -LiteralPath (Join-Path $fakeDir 'node.cmd') -Value '@exit /b 0' -Encoding ASCII
    } else {
      $fakeNpx = @'
#!/bin/sh
printf '%s\n' "$@" > "$IDD_TEST_NPX_ARGS"
exit 23
'@
      Set-Content -LiteralPath (Join-Path $fakeDir 'npx') -Value $fakeNpx -Encoding ASCII
      & chmod +x (Join-Path $fakeDir 'npx')
      Set-Content -LiteralPath (Join-Path $fakeDir 'node') -Value "#!/bin/sh`nexit 0`n" -Encoding ASCII
      & chmod +x (Join-Path $fakeDir 'node')
    }

    $originalPath = $env:PATH
    $originalCapture = $env:IDD_TEST_NPX_ARGS
    $originalPreference = $ErrorActionPreference
    try {
      $env:IDD_TEST_NPX_ARGS = $captureFile
      $env:PATH = "$fakeDir$([IO.Path]::PathSeparator)$originalPath"
      $ErrorActionPreference = 'Continue'
      $output = & $script:PwshExe -NoProfile -File $wrapper --probe-arg example 2>&1
      $exitCode = $LASTEXITCODE
      $capturedArgs = (Get-Content -LiteralPath $captureFile -Raw -ErrorAction SilentlyContinue) -replace '\r?\n', ' '
    } finally {
      $env:PATH = $originalPath
      $env:IDD_TEST_NPX_ARGS = $originalCapture
      $ErrorActionPreference = $originalPreference
      Remove-Item -LiteralPath $fakeDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    $exitCode | Should -Be 23
    $capturedArgs | Should -Not -BeNullOrEmpty
    $capturedArgs | Should -Match ([regex]::Escape("$helper --probe-arg example"))
    $capturedArgs | Should -Match ([regex]::Escape($script:UpstreamCommit))
  }

  It '<_> gives the CLI the profile directory as HOME, and the caller keeps its own' -ForEach $script:Twins -Skip:($env:OS -ne 'Windows_NT') {
    $wrapper = Join-Path $script:BinDir $_
    $fakeDir = Join-Path ([IO.Path]::GetTempPath()) ('idd-home-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $fakeDir -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $fakeDir 'npx.cmd') -Value "@echo HOME=%HOME%`r`n@exit /b 23" -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $fakeDir 'node.cmd') -Value '@exit /b 0' -Encoding ASCII
    # The child calls the twin in its own session, as an interactive shell does,
    # once with no HOME and once with a HOME on another drive.
    $probe = @(
      '$env:USERPROFILE = $env:IDD_TEST_PROFILE'
      'foreach ($caller in $null, "H:\") {'
      '  $env:HOME = $caller; & $env:IDD_TEST_TWIN; "status=$LASTEXITCODE after=[$env:HOME]"'
      '}'
    ) -join "`n"
    $originalPath = $env:PATH
    try {
      $env:PATH = "$fakeDir$([IO.Path]::PathSeparator)$originalPath"
      $env:IDD_TEST_PROFILE = $fakeDir
      $env:IDD_TEST_TWIN = $wrapper
      # Encoded, because Windows PowerShell 5.1 drops quotes inside an argument.
      $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($probe))
      $output = @(& $script:PwshExe -NoProfile -EncodedCommand $encoded)
    } finally {
      $env:PATH = $originalPath
      $env:IDD_TEST_PROFILE = $null
      $env:IDD_TEST_TWIN = $null
      Remove-Item -LiteralPath $fakeDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    ($output -join '|') | Should -BeExactly "HOME=$fakeDir|status=23 after=[]|HOME=$fakeDir|status=23 after=[H:\]"
  }

  It 'the Node.js floor probe accepts the accept rows and rejects the reject rows of the data file' {
    Get-Command node -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty -Because 'node is needed to evaluate the floor probe'
    foreach ($twin in $script:Twins) {
      # Take the probe from the twin itself, so the test checks the shipped expression.
      $line = Get-Content -LiteralPath (Join-Path $script:BinDir $twin) | Where-Object { $_ -match '^& node -e ".*" 2>\$null$' } | Select-Object -First 1
      $line | Should -Not -BeNullOrEmpty -Because "$twin must carry the floor probe"
      $js = [regex]::Match($line, '^& node -e "(.*)" 2>\$null$').Groups[1].Value
      foreach ($version in $script:AcceptVersions) {
        $probe = $js.Replace('process.versions.node', "'$version'")
        & node -e $probe 2>$null
        $LASTEXITCODE | Should -Be 0 -Because "$twin accepts Node $version"
      }
      foreach ($version in $script:RejectVersions) {
        $probe = $js.Replace('process.versions.node', "'$version'")
        & node -e $probe 2>$null
        $LASTEXITCODE | Should -Be 1 -Because "$twin rejects Node $version"
      }
    }
  }

  It 'the floor witness file has 3 floor, 6 accept, and 9 reject rows, and three rows match no clause' {
    $script:FloorVersions.Count | Should -Be 3
    $script:AcceptVersions.Count | Should -Be 6
    $script:RejectVersions.Count | Should -Be 9
    (@($script:FloorRows | Where-Object Clause -eq 'none' | ForEach-Object Version) -join ',') | Should -Be '23.11.0,25.0.0,20.11.0'
  }

  It 'the <_>.cmd launcher forwards the twin exit status when npx is missing' -ForEach @('idd-activation', 'idd-effective-config', 'idd-onboard') -Skip:($env:OS -ne 'Windows_NT') {
    $helper = $_
    # The launcher finds its twin by the deployed name, so stage both files
    # under their deployed names (chezmoi drops the executable_ prefix).
    $stageDir = Join-Path ([IO.Path]::GetTempPath()) ('idd-cmd-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stageDir -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $script:BinDir "executable_$helper.cmd") -Destination (Join-Path $stageDir "$helper.cmd")
    Copy-Item -LiteralPath (Join-Path $script:BinDir "executable_$helper.ps1") -Destination (Join-Path $stageDir "$helper.ps1")
    $launcher = Join-Path $stageDir "$helper.cmd"
    # System32 keeps where.exe, and the Windows PowerShell directory keeps
    # powershell.exe. Neither pwsh nor npx is on this PATH, so the twin's
    # npx guard answers, and the launcher must pass its exit status through.
    $systemDir = Join-Path $env:SystemRoot 'System32'
    $psDir = Join-Path $systemDir 'WindowsPowerShell\v1.0'
    $originalPath = $env:PATH
    $originalPreference = $ErrorActionPreference
    try {
      $ErrorActionPreference = 'Continue'
      $env:PATH = "$systemDir;$psDir"
      $output = & cmd.exe /d /c $launcher 2>&1
      $exitCode = $LASTEXITCODE
    } finally {
      $env:PATH = $originalPath
      $ErrorActionPreference = $originalPreference
      Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    $exitCode | Should -Be 1
    ($output | Out-String) | Should -Match 'npx is required'
  }

  It 'the <_>.cmd launcher dispatches arguments and the pinned release through its PowerShell twin' -ForEach @('idd-activation', 'idd-effective-config', 'idd-onboard') -Skip:($env:OS -ne 'Windows_NT') {
    $helper = $_
    $stageDir = Join-Path ([IO.Path]::GetTempPath()) ('idd-cmd-args-' + [guid]::NewGuid().ToString('N'))
    $fakeDir = Join-Path $stageDir 'bin'
    New-Item -ItemType Directory -Path $fakeDir -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $script:BinDir "executable_$helper.cmd") -Destination (Join-Path $stageDir "$helper.cmd")
    Copy-Item -LiteralPath (Join-Path $script:BinDir "executable_$helper.ps1") -Destination (Join-Path $stageDir "$helper.ps1")
    $captureFile = Join-Path $stageDir 'args.txt'
    $fakeNpx = @(
      '@echo off'
      '>"%IDD_TEST_NPX_ARGS%" echo %*'
      'exit /b 23'
    ) -join "`r`n"
    Set-Content -LiteralPath (Join-Path $fakeDir 'npx.cmd') -Value $fakeNpx -Encoding ASCII
    # The npx.ps1 that npm installs next to it loses the arguments, so it must not run.
    Set-Content -LiteralPath (Join-Path $fakeDir 'npx.ps1') -Value 'exit 98' -Encoding ASCII
    # The PowerShell twin probes Node before invoking npx; keep that probe passing.
    Set-Content -LiteralPath (Join-Path $fakeDir 'node.cmd') -Value '@exit /b 0' -Encoding ASCII
    $systemDir = Join-Path $env:SystemRoot 'System32'
    $psDir = Join-Path $systemDir 'WindowsPowerShell\v1.0'
    $originalPath = $env:PATH
    $originalCapture = $env:IDD_TEST_NPX_ARGS
    $originalPreference = $ErrorActionPreference
    try {
      $ErrorActionPreference = 'Continue'
      $env:IDD_TEST_NPX_ARGS = $captureFile
      $env:PATH = "$fakeDir;$systemDir;$psDir"
      $launcher = Join-Path $stageDir "$helper.cmd"
      $commandLine = "`"$launcher`" --probe-arg example"
      $output = & cmd.exe /d /c $commandLine 2>&1
      $exitCode = $LASTEXITCODE
      $capturedArgs = (Get-Content -LiteralPath $captureFile -Raw -ErrorAction SilentlyContinue) -replace '\r?\n', ' '
    } finally {
      $env:PATH = $originalPath
      $env:IDD_TEST_NPX_ARGS = $originalCapture
      $ErrorActionPreference = $originalPreference
      Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    $exitCode | Should -Be 23
    $capturedArgs | Should -Match ([regex]::Escape("$helper --probe-arg example"))
    $capturedArgs | Should -Match ([regex]::Escape($script:UpstreamCommit))
  }
}
