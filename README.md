# 🔴 My dotfiles

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Linting](https://github.com/kurone-kito/dotfiles/actions/workflows/lint.yml/badge.svg)](https://github.com/kurone-kito/dotfiles/actions/workflows/lint.yml)
[![CodeRabbit](https://img.shields.io/badge/review-CodeRabbit-green?logo=coderabbit)](https://www.coderabbit.ai/)

A collection of configuration files that we use.

## What's included

### Shell environments

- [bash](https://www.gnu.org/software/bash/) — interactive options,
  history, globbing
- [PowerShell](https://learn.microsoft.com/powershell/) — PSReadLine,
  profile shims for PS5/PS7/VS Code
- [zsh](https://www.zsh.org/) — completion, keybindings, XDG-compliant
  `ZDOTDIR`

### Shell plugins & prompt

- [sheldon](https://sheldon.cli.rs/) — zsh plugin manager
- [starship](https://starship.rs/) — cross-shell prompt theme

### Development tools

- [fzf](https://junegunn.github.io/fzf/) — fuzzy finder with key bindings,
  installed via mise
- [Homebrew](https://brew.sh/) — package manager PATH setup
- [mise](https://mise.jdx.dev/) — polyglot runtime manager
- [thefuck](https://github.com/nvbn/thefuck) — command correction
- Python venv — auto-activation helper

### Git

- [Git](https://git-scm.com/) — aliases, LFS, GPG signing, multi-profile
- [delta](https://github.com/dandavison/delta) — diff viewer, installed
  via mise; pinned to `0.18.2` on macOS since upstream stopped shipping
  `x86_64-apple-darwin` builds at v0.19.0 (mise has no per-arch
  restriction, so the pin covers Apple Silicon too), while Linux and
  Windows track `latest` (revisit around 2028-12)

### Editors & terminal

- [GNU Readline](https://tiswww.cwru.edu/php/chet/readline/rltop.html) —
input line editing
- [Neovim](https://neovim.io/) — editor configuration, installed via mise
- [psmux](https://github.com/psmux/psmux) — Windows-native tmux-compatible
  multiplexer
- [tmux](https://github.com/tmux/tmux) — terminal multiplexer
- [Vim](https://www.vim.org/) — legacy editor configuration that
  will be removed on 2027-01-15

### Network tools

- [curl](https://curl.se/) — transfer defaults
- [Wget](https://www.gnu.org/software/wget/) — download defaults

### Security

- [GnuPG](https://gnupg.org/) — agent and pinentry configuration
- [OpenSSH](https://www.openssh.com/) — host and identity configuration

### Containers

- [Docker](https://www.docker.com/) — daemon settings

### Productivity (via mise)

- [ghq](https://github.com/x-motemen/ghq) — remote repository management
- [GitHub CLI](https://cli.github.com/) — GitHub from the terminal
- [gwq](https://github.com/d-kuro/gwq) — Git worktree manager

### Task management

- [Taskwarrior](https://taskwarrior.org/) — task management; this
  repository only ships its config
  ([`home/dot_config/task/taskrc`](home/dot_config/task/taskrc)), not
  a mise-installed tool

### CLI tools (via mise)

- [nektos/act](https://github.com/nektos/act) — GitHub Actions runner for
  local execution
- [fastfetch](https://github.com/fastfetch-cli/fastfetch) — system
  information display (the first `mise install` may time out fetching
  the upstream release list; re-run it if that happens)
- [GitLab CLI](https://gitlab.com/gitlab-org/cli) — GitLab from the
  terminal
- [jq](https://jqlang.org/) — JSON processor
- [mkcert](https://github.com/FiloSottile/mkcert) — local TLS
  certificates (opt-in local CA setup on Windows; see
  [docs/mkcert-local-ca.md](docs/mkcert-local-ca.md))
- [ShellCheck](https://www.shellcheck.net/) — shell script linter
- [Supabase CLI](https://github.com/supabase/cli) — command-line interface
  for Supabase
- [tealdeer](https://github.com/tealdeer-rs/tealdeer) — `tldr` client
  (the installed command is `tldr`, not `tealdeer`)
- [Terraform](https://www.terraform.io/) — infrastructure as code
- [ttyd](https://github.com/tsl0922/ttyd) — terminal-sharing web server
  (also required by `vhs` below at runtime; not mise-managed on macOS
  since its aqua-registry entry has no macOS build — install it
  another way there, e.g. via Homebrew)
- [vhs](https://github.com/charmbracelet/vhs) — terminal session
  recorder, renders `.tape` scripts to GIF/video (requires `ttyd` and
  `ffmpeg` on `PATH` at runtime)
- [yq](https://github.com/mikefarah/yq) — YAML/JSON/XML processor
  (`mikefarah/yq`; not the unrelated Python `kislyuk/yq`)
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) — video/audio downloader
  (youtube-dl fork)

### AI coding assistants (via mise)

- [Antigravity CLI](https://antigravity.google/product/antigravity-cli)
- [Claude Code](https://docs.anthropic.com/en/docs/claude-code)
- [GitHub Copilot CLI](https://githubnext.com/projects/copilot-cli/)
- [Grok Build](https://grok.com/)
- [OpenAI Codex CLI](https://github.com/openai/codex)

### CodeRabbit critique delegate

The user-global CodeRabbit critique delegate and the issue-authoring draft
reviewer are off by default: a machine that applies this repository deploys
no `coderabbit-critique` or `coderabbit-authoring-review` launcher until you opt
in, because the delegate may send branch diffs and the draft reviewer may send
issue drafts to CodeRabbit. Enable it, and
choose a review depth, from chezmoi with this configuration:

```toml
[data.coderabbit]
review = true   # false (default) | true | "lite" | "deep"; true means "lite"
```

See the [CodeRabbit guide](docs/coderabbit-deep-review.md) for what each mode
deploys, how to turn it off again, and the migration note for machines that
relied on the old always-on deployment.

## Requirements

- [chezmoi](https://www.chezmoi.io/)
- [git](https://git-scm.com/)

Platform-specific runtime for profile generation scripts:

- **Windows**: [PowerShell 7+ (`pwsh`)](https://learn.microsoft.com/powershell/)
- **Linux/macOS/WSL**: `bash`

Optional: Node.js 22.23.5+, 24.2.0+, or 26+, on `PATH` or through
[mise](https://mise.jdx.dev/), installs the user-global IDD payload. With neither
Node.js nor mise, `chezmoi apply` skips it. With Node.js, the last script of the
apply fails in these cases, which the payload does not support:

- The home directory itself is a symbolic link.
- `XDG_DATA_HOME` is set to anything but `~/.local/share`.
- Windows denies directory symbolic links. Turn on Developer Mode or use an
  elevated shell.

On Windows, the first install and each version change can take more than ten
minutes.

## Quick start

Initialize from this repository and apply once:

```bash
chezmoi init kurone-kito/dotfiles --apply
```

During init, chezmoi generates `~/.config/chezmoi/chezmoi.toml` from
`.chezmoi.toml.tmpl` and prompts for:

- `git.name`
- `git.email`
- `git.signingkey` (optional, can be empty)

Every other `[data.*]` section (secret manager, SSH server hardening,
Zellij Web, WinGet User PATH packages, and more) is optional and
documented field-by-field in
[docs/chezmoi-toml-reference.md](docs/chezmoi-toml-reference.md).

After initialization, apply updates with:

```bash
chezmoi apply
```

### Windows note for mise

This repository owns the PowerShell profile through generated loader
shims. On Windows, `chezmoi apply` rewrites the standard profile files
to load `~/.config/powershell/profile.ps1`, so installer-added lines in
those files are replaced by design.

For `mise`, use a Windows install path that is already supported by this
repository before the first apply. `WinGet\Links` may be missing even
when `jdx.mise` is installed, so this repo also falls back to the actual
package bin directory:

- `%LOCALAPPDATA%\Microsoft\WinGet\Links`
- `%LOCALAPPDATA%\Microsoft\WinGet\Packages\jdx.mise_*\mise\bin`
- `%USERPROFILE%\.local\bin`

Custom `MISE_INSTALL_PATH` values are still not auto-detected today.

For why CLI tools and language runtimes live in mise instead of
[`kurone-kito/setup.windows`](https://github.com/kurone-kito/setup.windows)'s
WinGet/DSC definitions, and which tools stay on which side, see
[docs/setup-windows-boundary.md](docs/setup-windows-boundary.md).

### Windows note for psmux

This repository deploys a dedicated `~/.psmux.conf` on Windows. `psmux`
checks that file before `~/.tmux.conf`, so the wrapper sources the shared
`~/.tmux.conf` first and then enables `set -g allow-predictions on`.

That keeps PSReadLine inline predictions available inside `psmux` panes
without putting the psmux-only `allow-predictions` option in the shared
`~/.tmux.conf`, which standard tmux does not understand.

`psmux`'s `source-file` command does not support or strip tmux's `-q`
(quiet) flag, unlike real tmux — passing it produces a literal,
un-expanded path and a startup config warning instead of silently
skipping a missing file. Because of that, `~/.tmux.conf` is deployed
from a chezmoi template (`home/dot_tmux.conf.tmpl`) whose Windows
branch sources the optional `~/.tmux.conf.local` override through a
`Test-Path`-guarded `if-shell` instead of `source-file -q`; every other
platform keeps the plain `source-file -q ~/.tmux.conf.local` line,
since real tmux handles `-q` correctly there.

### Zellij Web

The shared Zellij config enables the built-in web server and session sharing
by default. For tailnet-only access from phones or other remote devices,
prefer keeping Zellij itself on `127.0.0.1` and publishing it through
`tailscale serve`.

The web server itself is already enabled and bound to `127.0.0.1` by
default; enable Tailscale publication and (on Windows) autostart in
`~/.config/chezmoi/chezmoi.toml` — see
[docs/chezmoi-toml-reference.md](docs/chezmoi-toml-reference.md#zellij-web-datazellij-datazellijweb)
for the full field list and defaults:

```toml
[data.zellij.web.tailscale]
enabled = true

[data.zellij.web.windows]
autostart = "onlogon"
```

Then apply:

```bash
chezmoi apply
```

On Windows, `autostart = "onlogon"` registers a per-user Scheduled Task that
calls `~/.local/bin/ensure-zellij-web.ps1` after logon. When
`[data.zellij.web.tailscale].enabled = true`, the same wrapper also reconciles
`tailscale serve` so the tailnet route keeps pointing at the local Zellij
listener. The wrapper can also be used manually over Microsoft OpenSSH after a
reboot without requiring a separate Windows service:

```powershell
pwsh ~/.local/bin/ensure-zellij-web.ps1
```

On Ubuntu native (non-WSL), you can instead opt into a user service:

```toml
[data.zellij.web.linux]
autostart = "systemd-user"
```

This installs `~/.config/systemd/user/zellij-web.service` and a
`run_onchange_after` helper that enables and restarts it with
`systemctl --user`. For persistence after logout or reboot without an
interactive login, enable linger once:

```bash
sudo loginctl enable-linger "$USER"
```

On macOS, the future equivalent is:

```toml
[data.zellij.web.macos]
autostart = "launchagent"
```

which deploys `~/Library/LaunchAgents/com.kurone-kito.zellij-web.plist` and
loads it with `launchctl`.

Create a login token with:

```bash
zellij web --create-token
```

Verify the published tailnet endpoint with:

```bash
tailscale serve status
```

If `base_url` is set, the wrapper publishes the same subpath via
`tailscale serve --set-path`, so a config such as `base_url = "/zellij"`
becomes `https://<machine>.ts.net/zellij`.

If you intentionally bind beyond `127.0.0.1`, configure `cert` and `key`
instead and treat that as a separate direct-LAN/TLS setup. For smartphone
access, prefer a private network such as Tailscale over direct Internet
exposure.

## Git user/profile management

This repository manages `~/.config/git/config` via
`home/dot_config/git/config.tmpl`.

- `[user]` is rendered from `data.git` in `~/.config/chezmoi/chezmoi.toml`
- GPG signing settings are enabled only when `signingkey` is non-empty
- SSH commit signing is exposed as opt-in fallback aliases
  (`git commit-ssh`, `git tag-ssh`, `git rebase-ssh`) via
  `secret.ssh.keys.<label>.signing_fallback` (global) and
  `signing_profiles` (per-profile). Plain `git commit` keeps using
  GPG; the SSH aliases are intended for CI, AI agents, and
  pinentry-blocked sessions. See
  [docs/secret-manager-setup.md](docs/secret-manager-setup.md) for
  the schema, resolution policy, and the
  `git rebase-ssh --continue` caveat
- Run `gpg-cache` once per session when you want to warm `gpg-agent`
  before long signing-heavy workflows
- Directory-based identities are handled with `includeIf`

### Add directory-specific Git profiles

Edit `~/.config/chezmoi/chezmoi.toml` and add one or more profiles (see
[docs/chezmoi-toml-reference.md](docs/chezmoi-toml-reference.md#git-identity-datagit-datagitprofileslabel)
for the full field list, including the optional `sshhost` and
`signing_format` fields):

```toml
[data.git.profiles.work]
name = "Work Name"
email = "work@example.com"
gitdir = "~/ghq/github.com/your-org/" # must end with /
```

Then run:

```bash
chezmoi apply
```

If you use GPG commit signing and want to avoid repeated prompts during
an extended session, warm the agent cache once up front:

```bash
gpg-cache
```

This performs a throwaway signature to unlock the key cache without
creating a real Git object.

Generated profile files:

- `~/.config/git/profiles/<profile-name>`

Script selection is OS-aware:

- Windows uses `run_onchange_after_generate-git-profiles.ps1.tmpl`
- Linux/macOS/WSL uses `run_onchange_after_generate-git-profiles.sh.tmpl`

## Secret management

GPG keys, SSH keys, and SSH host configuration can be automatically
deployed from an external secret manager (Bitwarden, 1Password, or
KeePassXC). See [docs/secret-manager-setup.md](docs/secret-manager-setup.md)
for detailed setup instructions.

## Troubleshooting

If `chezmoi apply` uses unexpected or outdated templates, verify the active
source directory:

```bash
chezmoi source-path
```

If it is not this repository, re-initialize source and apply again:

```bash
chezmoi init <your-repo-or-local-path> --apply
```

### Claude Code autoupdater vs. mise

Claude Code is installed by mise under the bare registry shorthand
`claude`, which mise resolves to `aqua:anthropics/claude-code` (`mise
tool claude` confirms; checked on mise 2026.10.1). That installs the
upstream release binary with checksum verification, so there is no npm
postinstall step and no `allow_builds` opt-in. Update it through mise
(`mise upgrade claude`).

When `mise` is on `PATH`, `chezmoi apply` also sets
`env.DISABLE_AUTOUPDATER = "1"` in `~/.claude/settings.json` (merging
only that one key; any other settings already there are left
untouched) — this whole reconciliation step is skipped, with no
changes to `settings.json`, on systems where `mise` is unavailable.
The setting keeps Claude Code's own background update check from
changing the installation mise manages.

`DISABLE_AUTOUPDATER` disables only the background autoupdate check;
manual `claude update` is not blocked. The stronger `DISABLE_UPDATES`
(which also blocks manual updates) is deliberately not used. On a
mise-managed install, prefer `mise upgrade claude`: `claude update` is
Claude Code's own updater, and mise does not control what it writes.

A machine set up before the aqua install ran Claude Code from npm
(`npm:@anthropic-ai/claude-code`). Claude Code's own background
autoupdater ran `npm install -g @anthropic-ai/claude-code@latest`
against whatever `npm` is currently active, which resolves to
mise-managed Node.js's own global install location — not the isolated
copy mise manages. Left unchecked, the autoupdater wrote a second,
mise-invisible copy of `@anthropic-ai/claude-code` directly into that
global install location — wherever the mise-managed `npm` itself
reports as its configured prefix (`npm config get prefix`), resolved on
both POSIX and Windows rather than assumed to equal the Node.js install
directory, since a user-level `.npmrc` or `NPM_CONFIG_PREFIX` can
override it on either platform, and npm's Windows default
(`%AppData%\npm`) diverges from the Node.js install directory even
without any override — and PATH ordering makes that stray copy win over
the mise-managed one — so `claude --version` and `mise ls --current` can
silently disagree. The same `chezmoi apply` still detects and removes
that stray copy when it finds one, but only once the mise-managed
`claude` install is confirmed present, resolvable, and actually runs
(its own executable, found through `mise bin-paths claude` rather than
whatever `claude` comes first on `PATH`, answers `--version`), so a
repair can never leave `claude` non-functional. If the npm prefix
itself cannot be resolved, the stray-copy check is skipped entirely
rather than guessing a path.

A machine that installed the old npm entry still holds that
mise-managed install on disk after the config stops listing it. It can
stay, or you can remove it once:

```bash
mise uninstall "npm:@anthropic-ai/claude-code" --all
```

Keep the double quotes. On Windows, `cmd.exe` has no single-quote string
syntax at all and passes `'...'` through literally instead of stripping
the quotes, breaking the command; PowerShell tolerates either quote
style, but double quotes keep the command copy-paste-safe across bash,
PowerShell, and `cmd.exe` alike.

## Testing

Platform-specific unit tests verify the profile generation scripts.

### Prerequisites

Bash tests use [bats-core](https://github.com/bats-core/bats-core)
installed as git submodules:

```bash
git submodule update --init --recursive
```

PowerShell tests use [Pester 5+](https://pester.dev/). Install it if
it is not already available:

```powershell
Install-Module Pester -MinimumVersion 5.0 -Force -SkipPublisherCheck
```

### Running tests

Run the full checks through the queue wrapper, so that parallel sessions
do not overload the host (see
[docs/pueue-validation-queue.md](docs/pueue-validation-queue.md)). Lint
and spelling (Markdown lint with auto-fix, then cspell) first, then the
tests (bats, plus Pester when the branch touches a PowerShell-relevant
path):

```bash
scripts/with-pueue.sh scripts/run-fix-validate.sh
scripts/with-pueue.sh scripts/run-validate.sh
```

Without `pueue` the wrapper simply runs the command, unless the
rendered `~/.config/dotfiles/pueue-parallelism` file is corrupt: then it
stops with status 2 first. It is a bash script: on Windows, use it from
WSL to get the queue (in Git Bash it runs the command directly).

The suites that `scripts/run-validate.sh` runs can also be run directly
(not queued) for a single file or a single suite, never as the full run.

**Bash** (Linux/macOS/WSL):

```bash
tests/bash/helpers/bats-core/bin/bats tests/bash/
tests/bash/helpers/bats-core/bin/bats tests/bash/with-pueue.bats  # one file
```

**PowerShell** (Windows):

```powershell
Invoke-Pester tests/powershell/ -Output Detailed
```

On non-Windows `pwsh`, Windows-only Pester scopes are skipped. The
authoritative full PowerShell run remains Windows local execution and
Windows CI: the required `PowerShell tests (Pester)` job (PowerShell 7)
and the advisory `PowerShell 5.1 tests (Pester)` job (Windows
PowerShell 5.1). The Unix-scoped tests (marked
`-Skip:($IsWindows -ne $false)`) run on Linux in the advisory
`PowerShell tests (Pester, Linux)` job.

`scripts/run-validate.sh` runs both suites, but skips the PowerShell
one when the current branch's diff touches no PowerShell-relevant
path — this is what `pre-push-validate`/`post-fix-validate` invoke
(through the wrapper).

CI runs both suites automatically on pushes to `master` and on pull requests.

## Contributing

Welcome to contribute to this repository! For more details,
please refer to [CONTRIBUTING.md](.github/CONTRIBUTING.md).

## License

[MIT](./LICENSE)
