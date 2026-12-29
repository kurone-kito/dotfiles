#!/usr/bin/env pwsh
# Windows twin of executable_idd-effective-config (POSIX sh): exposes the
# upstream `idd-effective-config` helper of kurone-kito/idd-skill v0.21.0
# for the user-global IDD payload (dotfiles issue #676; originally introduced
# by #646 under roadmap #643). It runs commit
# b14123a12aef46366d59e7569b222c89170efbbf from its codeload
# tarball through npx, which caches the package itself; nothing is
# installed globally.
#
# The upstream CLI exits 0 with no output on a Node.js below its engines
# floor, and a bare `& npx` leaves $LASTEXITCODE unset when npx is missing,
# which would report success. So check for npx and that floor first, and
# exit 1 with a message instead.
#
# Usage: idd-effective-config [--key <dotted.path>] [--no-user-global] [-h|--help]
if (-not (Get-Command npx -ErrorAction SilentlyContinue)) {
  [Console]::Error.WriteLine('idd-effective-config: npx is required (Node.js 22.23.5+, 24.2.0+, or 26+)')
  exit 1
}
& node -e "const [a, b, c] = process.versions.node.split('.').map(Number); process.exit((a === 22 && (b > 23 || (b === 23 && c >= 5))) || (a === 24 && b >= 2) || a >= 26 ? 0 : 1);" 2>$null
if ($LASTEXITCODE -ne 0) {
  [Console]::Error.WriteLine('idd-effective-config: needs Node.js 22.23.5+, 24.2.0+, or 26+')
  exit 1
}
# The upstream CLI finds the user-global directories only from HOME or the XDG
# variables. Native Windows shells set neither, and chezmoi deploys to
# USERPROFILE there, whatever HOME says. A caller in the same PowerShell
# session gets its environment back unchanged.
$callerHome = $env:HOME
if ($env:OS -eq 'Windows_NT') { $env:HOME = $env:USERPROFILE }
try {
  & npx --yes --package 'https://codeload.github.com/kurone-kito/idd-skill/tar.gz/b14123a12aef46366d59e7569b222c89170efbbf' idd-effective-config @args
  $status = $LASTEXITCODE
} finally {
  # Also after Ctrl+C.
  $env:HOME = $callerHome
}
exit $status
