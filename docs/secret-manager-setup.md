---
type: guide
title: Secret manager setup
description: Explains how to configure chezmoi to retrieve GPG keys, SSH keys, and SSH host configuration from an external secret manager.
---

# Secret manager setup

This guide explains how to configure chezmoi to retrieve GPG keys,
SSH keys, and SSH host configuration from an external secret manager.

See also: [chezmoi.toml Configuration Reference](chezmoi-toml-reference.md)
for the complete field-by-field schema of every `data.secret.*` section
(and every other `[data.*]` section) covered here.

## Identity model

This dotfiles setup supports **multiple identities** (e.g., personal,
work, open source). Understanding how the pieces connect is key to
configuring secrets correctly.

### How identities map across sections

```txt
┌─────────────────────────────────────────────────────────────────┐
│ data.git.*  (PRIMARY identity — used globally by default)       │
│   name, email, signingkey ──────┐                               │
│                                 │ GPG fingerprint               │
│ data.git.profiles.<key>         │ matches the key               │
│   (directory-scoped overrides)  │ imported from:                │
│   name, email, signingkey ──┐   │                               │
│   sshhost (optional) ──┐    │   │                               │
│                        │    │   │                               │
├────────────────────────┼────┼───┼───────────────────────────────┤
│ url.insteadOf          │    │   │                               │
│   (auto-generated when │    │   │                               │
│   sshhost is set;      │    │   │                               │
│   routes ghq clones    │    │   │                               │
│   through SSH alias) ──┘    │   │                               │
├─────────────────────────────┼───┼───────────────────────────────┤
│ data.secret.gpg.<label>     │   │                               │
│   item ─── secret manager ──┼───┘  imports private key whose    │
│            item name        │      fingerprint matches          │
│                             │      a signingkey above           │
├─────────────────────────────┼───────────────────────────────────┤
│ data.secret.ssh.keys.<label>│                                   │
│   item ─── secret manager item name                             │
│   filename ─── target file under ~/.ssh/  ──┐                   │
│                                             │ referenced by     │
│ data.secret.ssh.hosts.<alias>               │                   │
│   hostname, user, port (optional)           │                   │
│   identity ─── must match a filename above ─┘                   │
├─────────────────────────────────────────────────────────────────┤
│ data.ghq.clone.<label>  (optional — bulk clone)                 │
│   owner ─── GitHub user/org to clone from                       │
│   token_item ─── secret manager item for GitHub PAT             │
│   hostname ─── GitHub host (default: github.com)                │
└─────────────────────────────────────────────────────────────────┘
```

- **`data.git.*`** is the **primary** identity. It applies to all
  repositories unless overridden by a profile.
- **`data.git.profiles.*`** are **directory-scoped overrides**.
  Repositories under the specified `gitdir` path use the profile's
  name, email, and signing key instead. When `sshhost` is set, ghq
  clones are automatically routed through the matching SSH alias
  (see [ghq-workflow.md](./ghq-workflow.md)).
- **`data.secret.gpg.*`** lists GPG key items to import. Each
  corresponds to a `signingkey` fingerprint in git config.
- **`data.secret.ssh.keys.*`** lists SSH key pairs to deploy. The
  `filename` determines the file written under `~/.ssh/`.
- **`data.secret.ssh.hosts.*`** maps host aliases to SSH keys via
  the `identity` field, which must match a `filename` above.

### Naming conventions

The `<label>` in each TOML section (e.g., `gpg.personal`,
`ssh.keys.work`) is a **user-chosen identifier**. It:

- Has no effect on the secret manager or deployed files
- Must be a valid TOML bare key (lowercase, hyphens, underscores)
- Should be **consistent across sections** for traceability
  (e.g., use `work` for `gpg.work`, `ssh.keys.work`,
  and `ssh.hosts.github-work`)

For SSH hosts serving multiple identities, use the pattern
`<service>-<identity>` (e.g., `github-personal`, `gitlab-work`).

You can add as many identities as needed — just repeat the pattern
with a new label.

> **TOML key quoting:** If a key contains **dots** (e.g., a domain
> name like `github.com`), you must **quote** it in the TOML section
> header. Otherwise TOML interprets dots as nested table delimiters.
>
> ```toml
> # ✗ Wrong — TOML parses this as hosts → github → com
> [data.secret.ssh.hosts.github.com]
>
> # ✓ Correct — quoted key preserves the literal dot
> [data.secret.ssh.hosts."github.com"]
> ```

## Supported secret managers

| Manager                             | CLI tool        | chezmoi functions                                          |
| ----------------------------------- | --------------- | ---------------------------------------------------------- |
| [Bitwarden](https://bitwarden.com/) | `bw`            | `bitwarden`, `bitwardenFields`, `bitwardenAttachmentByRef` |
| [1Password](https://1password.com/) | `op`            | `onepasswordRead`, `onepasswordDocument`                   |
| [KeePassXC](https://keepassxc.org/) | `keepassxc-cli` | `keepassxc`, `keepassxcAttribute`                          |
| Local files                         |                 | `output` (reads via `cat` / `Get-Content`)                 |

## Prerequisites

1. Install and configure your secret manager CLI
2. Authenticate before running `chezmoi apply`

### Bitwarden example

```bash
# Install. Before the first apply, use whichever install is available;
# a packaged CLI may still hit the reported ETIMEOUT during that first
# apply, and the cause of that report is unproven. Afterwards these
# dotfiles manage the npm distribution through mise (see "Bitwarden CLI
# on npm" below). Only that distribution is known to run on a Node.js
# you control; another build may bundle its own runtime.
sudo apt install bitwarden-cli   # Debian/Ubuntu
brew install bitwarden-cli       # macOS
winget install Bitwarden.CLI     # Windows

# Log in and unlock
bw login
export BW_SESSION="$(bw unlock --raw)"
stty sane
```

> **Tip:** chezmoi caches `BW_SESSION` during a single `chezmoi apply`
> run, so you only need to unlock once per session.
>
> On some terminals (observed on WSL), `bw unlock --raw` can leave the
> controlling TTY in a broken state and make a later chezmoi overwrite
> prompt stop accepting input. If that happens, run `stty sane` after
> unlocking. After these dotfiles have been applied once, the preferred
> interactive workflow is the `bw_unlock` shell function (`bw-unlock`
> alias), which performs the unlock and TTY repair in the current shell.
> The important boundary is returning to the **next shell prompt** before
> running `chezmoi apply`; chaining unlock and apply on the same command
> line can still reproduce the issue.

<!-- cspell:words autoselection ENETUNREACH ETIMEOUT -->

### Bitwarden CLI on npm

`home/dot_config/mise/config.toml` installs `bw` through mise's npm
backend (`npm:@bitwarden/cli`) instead of the bare `bitwarden`
shorthand, which resolves to the packaged build. This is a documented
exception to the registry-shorthand migration; see
[setup-windows-boundary.md](setup-windows-boundary.md) and the comment
beside the entry. The npm distribution runs `build/bw.js` through
`#!/usr/bin/env node`, so the Node.js runtime and its `NODE_OPTIONS` are
yours to control. The packaged build that the shorthand resolves to
bundles its own runtime, which changing the system Node.js does not
affect.

The reason is an operator report: `chezmoi apply` often failed with
`ETIMEOUT` using the packaged CLI (IPv4 attempts timed out, IPv6
attempts returned `ENETUNREACH`), and the npm CLI on Node.js Jod LTS
with a 2000ms address-selection budget improved it. The exact upstream
cause is not proven, so treat this as a mitigation, not a diagnosis.

**Requirements.** The npm CLI needs Node.js 22 or later and npm 10 or
later (checked on 2026.9.1). The mise config already installs a managed
Node.js. The shorthand should be reconsidered only after the affected
workflow is verified with the packaged CLI.

**The Node.js default.** Node.js gives every non-final connection
attempt its own address-selection budget, normally 250ms. After mise is
initialized, the shared POSIX profile
(`conf.d/65-node-options.sh`, Bash and Zsh) and the PowerShell profile
(`conf.d/35-node-options.ps1`) export
`--network-family-autoselection-attempt-timeout=2000` through
`NODE_OPTIONS`, so `bw` started by `chezmoi apply` inherits it. The
rules are:

- Existing `NODE_OPTIONS` content is kept as is and the default is
  appended after it, only when the exact option is absent. Equals,
  space-separated, double-quoted and underscore spellings all count as
  present, and an existing value always wins.
- A different option that merely shares the prefix, such as
  `--network-family-autoselection`, does not count.
- Nothing is added when `node` is missing, when the resolved `node`
  rejects the option, or when `NODE_OPTIONS` is malformed (for example an
  unterminated quote). Startup stays quiet. The check runs one local
  `node -e 0` per fresh shell that did not inherit the option, with mise
  auto-install and network access switched off.

**Check the runtime.** None of these commands prints vault content or a
session token; avoid `bw status`, which shows the account and server.
With mise's current npm backend, the `bw` it provides for the npm
distribution is a small shim script under an `npm-bitwarden-cli` install
directory. It runs the CLI's `build/bw.js` with the first `node` on
`PATH`, so that `node` and `NODE_OPTIONS` decide how it behaves.

```bash
command -v bw
mise which bw   # an npm-bitwarden-cli path means the npm distribution
bw --version
node --version
node -p 'net.getDefaultAutoSelectFamilyAttemptTimeout()'   # 2000 with the default
printf '%s\n' "$NODE_OPTIONS"
```

```powershell
Get-Command bw
mise which bw
bw --version
node --version
node -p 'net.getDefaultAutoSelectFamilyAttemptTimeout()'
$env:NODE_OPTIONS
```

**First apply or an already-running shell.** A profile change cannot
repair the same `chezmoi apply` that deploys it: the profile files are
deployed by that apply, and `run_onchange_after_50-install-mise-tools`
installs the npm CLI in an after script, while secret templates can
call `bw` earlier. Before such an apply, or in a shell that started
before the profile was deployed, set the option yourself with a
simplified version of the same merge rule (skip it when `NODE_OPTIONS`
already holds the option as a whole argument, unquoted or double-quoted).
Only the profile parses quoting fully; the snippets can over-match when
a quote opens inside another argument. Afterwards, start a new login
shell (`exec "$SHELL" -l`) or reload the profile
(`. $PROFILE.CurrentUserAllHosts` in PowerShell). The deployed profile
then finds the option you exported already present and keeps it; unset
the variable first if you want the profile to decide again. The option
only helps a `bw` that runs on a Node.js you control; a packaged build
that bundles its own runtime may not honor it until `mise install` has
provided the npm CLI.

<!-- test-snippet: first-apply-bash -->
```bash
case " ${NODE_OPTIONS-} " in
  *[\ \"]--network[-_]family[-_]autoselection[-_]attempt[-_]timeout[=\ \"]*) ;;
  *) export NODE_OPTIONS="${NODE_OPTIONS:+$NODE_OPTIONS }--network-family-autoselection-attempt-timeout=2000" ;;
esac
```

<!-- test-snippet: first-apply-powershell -->
```powershell
if ($env:NODE_OPTIONS -cnotmatch '(^|[ "])--network[-_]family[-_]autoselection[-_]attempt[-_]timeout($|[= "])') {
  $env:NODE_OPTIONS = (@($env:NODE_OPTIONS, '--network-family-autoselection-attempt-timeout=2000') |
    Where-Object { $_ }) -join ' '
}
```

These snippets skip the support check that the profile runs. On a
Node.js that rejects the option, every `node` start, including `bw`,
then fails with exit status 9, so run this check first and skip the
snippet when it does not exit with 0. The Bash form sets the variable
for that one command, with mise auto-install and network access off so a
mise shim cannot start an install:

<!-- test-snippet: support-check-bash -->
```bash
MISE_AUTO_INSTALL=0 MISE_EXEC_AUTO_INSTALL=0 MISE_OFFLINE=1 \
  NODE_OPTIONS=--network-family-autoselection-attempt-timeout=2000 node -e 0
echo $?
```

The PowerShell form sets the same variables and puts them back afterwards:

<!-- test-snippet: support-check-powershell -->
```powershell
$names = 'NODE_OPTIONS', 'MISE_AUTO_INSTALL', 'MISE_EXEC_AUTO_INSTALL', 'MISE_OFFLINE'
$saved = @{}
foreach ($name in $names) { $saved[$name] = [Environment]::GetEnvironmentVariable($name) }
try {
  $env:NODE_OPTIONS = '--network-family-autoselection-attempt-timeout=2000'
  $env:MISE_AUTO_INSTALL = '0'
  $env:MISE_EXEC_AUTO_INSTALL = '0'
  $env:MISE_OFFLINE = '1'
  $global:LASTEXITCODE = $null
  node -e 0
  $LASTEXITCODE   # 0 means accepted; a "not recognized" error means node was not found
} finally {
  foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
}
```

Unlocking is unchanged: keep using `bw_unlock` and `BW_SESSION` as
described above.

**Automation without the profile.** Cron jobs, systemd units, CI steps
and other processes that are neither login nor interactive shells do
not read the Bash or Zsh profile files, and `pwsh -NoProfile` skips the
PowerShell profile, so they must pass the option in their own
environment. A shell step can append it to whatever the job already
sets. Unlike the profile, it appends even when the option is already
there, and Node.js then uses the last occurrence, so this value replaces
any earlier value of the same option:

<!-- test-snippet: automation-bash -->
```bash
env NODE_OPTIONS="${NODE_OPTIONS:+$NODE_OPTIONS }--network-family-autoselection-attempt-timeout=2000" chezmoi apply
```

A launcher that does not expand shell syntax, such as a systemd
`Environment=` line or a crontab variable, needs the final literal value
written out instead.

**Limits.**

- The default applies to every Node.js tool started from the shell, not
  only `bw`, and can delay the fallback to another address by up to the
  configured budget per failed attempt.
- It does not fix IPv6 reachability, force IPv4, disable address
  autoselection, or change any HTTP timeout. Node.js ignores it when a
  connection selects an address family or a local address explicitly, so
  a literal IPv4-only failure needs separate diagnosis. If a failure
  persists, collect sanitized runtime and address evidence instead of
  raising 2000ms repeatedly.
- The support check runs once at shell startup, not per directory. A
  project that selects an older Node.js through `mise`, `.node-version`
  or `.nvmrc` may then fail every `node` start with a message saying the
  option is not allowed in `NODE_OPTIONS` (exit status 9). Remove or
  replace the option in that shell.

**Override or remove it.** An explicit value is never overwritten, but
only if it is already in `NODE_OPTIONS` when the profile runs; the
commands below change the current shell only, and a new terminal gets
the default again.

```bash
# Use another value in this shell (replaces the whole value):
export NODE_OPTIONS="--network-family-autoselection-attempt-timeout=5000"

# Drop the option from this shell (this also drops other NODE_OPTIONS
# content, so re-export what you still need):
unset NODE_OPTIONS
```

```powershell
# Use another value in this shell (replaces the whole value):
$env:NODE_OPTIONS = '--network-family-autoselection-attempt-timeout=5000'

# Drop the option (and any other NODE_OPTIONS content) from this shell:
Remove-Item Env:NODE_OPTIONS
```

To keep another value in every new shell, set it in a file that you own
and that sorts before the managed entry, so the profile finds it
already present. These examples replace `NODE_OPTIONS` rather than
merging into it, so add any other options you need to the value.
Chezmoi does not touch files it does not manage:

```bash
# ~/.config/shell/conf.d/64-node-options-local.sh (Bash and Zsh)
export NODE_OPTIONS="--network-family-autoselection-attempt-timeout=5000"
```

```powershell
# ~/.config/powershell/conf.d/34-node-options-local.ps1
$env:NODE_OPTIONS = '--network-family-autoselection-attempt-timeout=5000'
```

## Organizing secrets in Bitwarden

Create items with descriptive names and store keys as **attachments**:

### GPG keys

For each GPG identity, create a Bitwarden item:

- **Item name:** `GPG Key - Personal` (or `GPG Key - Work`, etc.)
- **Attachments:**
  - `private.asc` — armored GPG private key
    (`gpg --export-secret-keys --armor KEY_ID > private.asc`)
  - `public.asc` — armored GPG public key
    (`gpg --export --armor KEY_ID > public.asc`)

### SSH keys

For each SSH key pair, create a Bitwarden **SSH key** item
(not a regular item with attachments):

1. In Bitwarden, select **New** → **SSH key**
2. Import or paste your private key (OpenSSH or PKCS#8 format)
3. Bitwarden automatically derives the public key and fingerprint
4. Name the item descriptively (e.g., `SSH Key - Personal`)

The deploy script retrieves the structured `sshKey.privateKey` and
`sshKey.publicKey` fields directly — no attachments needed.

## Configuring chezmoi

### First-time setup

During `chezmoi init`, you will be prompted for the secret manager:

```text
Secret manager (bitwarden, onepassword, keepassxc, none): bitwarden
```

### Adding GPG keys

Edit `~/.config/chezmoi/chezmoi.toml`:

```toml
[data.secret]
manager = "bitwarden"

# Label is user-defined; add as many as needed
[data.secret.gpg.personal]
item = "GPG Key - Personal"

[data.secret.gpg.work]
item = "GPG Key - Work"

[data.secret.gpg.oss]
item = "GPG Key - OSS"
```

The `item` value must match the **exact item name** in your Bitwarden
vault.

### Adding SSH keys

```toml
# Label is user-defined; filename is the target file under ~/.ssh/
[data.secret.ssh.keys.personal]
item = "SSH Key - Personal"
filename = "id_ed25519_personal"

[data.secret.ssh.keys.work]
item = "SSH Key - Work"
filename = "id_ed25519_work"

[data.secret.ssh.keys.oss]
item = "SSH Key - OSS"
filename = "id_ed25519_oss"
```

- `item` — Bitwarden SSH Key item name (native SSH key type)
- `filename` — target filename under `~/.ssh/` (without path)
- `signing_fallback` — optional `true` to register this key as the
  SSH **fallback** signing key. Plain `git commit` still uses GPG
  (or stays unsigned), but `git commit-ssh`, `git tag-ssh`, and
  `git rebase-ssh` aliases sign with this key via path-style
  `user.signingkey = <abs>/.ssh/<filename>.pub`. At most one key
  may set this. Use the SSH fallback in non-interactive contexts
  (CI, AI agents) or when `gpg-agent`/pinentry hangs.
- `signing_profiles` — optional list of profile labels (matching
  keys under `[data.git.profiles.*]`); each listed profile's
  include file gets the same scope-local `commit-ssh`/`tag-ssh`/
  `rebase-ssh` aliases (and `[gpg] format = ssh` only when the
  profile has no GPG `signingkey` of its own).

When SSH signing is opted in, `chezmoi apply` validates the
configuration and aborts with a clear error if:

- two keys both set `signing_fallback = true`, or
- `signing_profiles` references a profile that does not exist, or
- a stale `primary_signing` field is present (rename it to
  `signing_fallback`), or
- `git.signing_format = "ssh"` is set without exactly one resolvable
  fallback key.

Resolution order for the **primary** signing format is:
explicit `signing_format` > GPG fingerprint > SSH fallback > none.
GPG-only configurations render byte-identically to the pre-fallback
behavior; SSH only becomes the primary format when there is no GPG
fingerprint at the same scope, or when `signing_format = "ssh"` is
set explicitly.

Notes:

- Requires Git 2.34+ for SSH signature support.
- Register the public key on GitHub as a **Signing key** (separate
  from Authentication key) for the "Verified" badge to appear.
- Key paths are written as absolute, forward-slash forms (e.g.
  `/home/user/.ssh/<filename>.pub`) so `ssh-keygen` resolves them
  on Git for Windows, MSYS, WSL, Linux, and macOS alike.
- Renaming `filename` after deploy leaves the old file in
  `~/.ssh/`; remove it manually if rotating.
- `git rebase-ssh` only signs the initial invocation. To continue
  an interrupted rebase with SSH signing still active, run
  `git rebase-ssh --continue` (or `--abort` / `--skip`); plain
  `git rebase --continue` reverts to GPG-primary signing.

### Adding SSH hosts

```toml
# Alias is user-defined; identity must match a filename above
[data.secret.ssh.hosts.github-personal]
hostname = "github.com"
user = "git"
identity = "id_ed25519_personal"

[data.secret.ssh.hosts.gitlab-work]
hostname = "gitlab.example.com"
user = "git"
identity = "id_ed25519_work"
port = 2222

[data.secret.ssh.hosts.github-oss]
hostname = "github.com"
user = "git"
identity = "id_ed25519_oss"
```

- `hostname` — remote host address
- `user` — SSH user (defaults to `git` if omitted)
- `identity` — filename of the SSH key (must match a `filename` in
  `ssh.keys`)
- `port` — SSH port number (optional; omit for default 22)

To **override the default connection** for a domain (e.g., use a
specific key for all `github.com` access), quote the domain name
as the alias:

```toml
# Overrides the default SSH connection to github.com
[data.secret.ssh.hosts."github.com"]
hostname = "github.com"
user = "git"
identity = "id_ed25519_personal"
```

This generates:

```text
Host github.com
  HostName github.com
  User git
  IdentityFile ~/.ssh/id_ed25519_personal
```

> **Note:** When overriding a real hostname, you can only bind **one
> key** to that host. If you need multiple identities for the same
> service (e.g., two GitHub accounts), use distinct aliases like
> `github-personal` and `github-work` instead.

This generates `~/.ssh/config` entries like:

```text
Host github-personal
  HostName github.com
  User git
  IdentityFile ~/.ssh/id_ed25519_personal

Host gitlab-work
  HostName gitlab.example.com
  Port 2222
  User git
  IdentityFile ~/.ssh/id_ed25519_work
```

### Complete multi-identity example

For a full worked `chezmoi.toml` combining a primary identity, two
directory-scoped profiles, GPG keys, SSH keys, and SSH hosts, see the
["Complete example"](chezmoi-toml-reference.md#complete-example) section
of the chezmoi.toml Configuration Reference.

## Applying

```bash
# Ensure secret manager is unlocked
export BW_SESSION="$(bw unlock --raw)"
stty sane

# Apply (first run imports GPG keys and deploys SSH keys)
chezmoi apply
```

After this repository has been applied at least once, the recommended
Bitwarden workflow on interactive shells is:

```bash
# Wait for the next prompt after this command finishes.
bw-unlock --sync

# Run this as a separate command, not with `&&`.
chezmoi apply
```

`bw_unlock` runs `bw sync` (when requested), unlocks Bitwarden in the
current shell, exports `BW_SESSION`, and repairs the terminal state with
`stty sane`. This mirrors the manually confirmed recovery path more
closely than script wrappers when inline `bw unlock --raw` causes
chezmoi prompts such as `X has changed since chezmoi last wrote it?` to
stop responding. In this environment, the shell prompt boundary itself
appears to matter, so do not chain unlock and apply on one line.

If you need a one-off helper before the shell function has been deployed,
you can still use:

```bash
eval "$(bw-unlock-env --sync)"
chezmoi apply
```

`bw-unlock-exec --sync -- chezmoi apply` remains available for
non-interactive wrappers, but it does **not** create a prompt boundary.
If prompt input still fails on your terminal, prefer `bw_unlock` /
`bw-unlock` and run `chezmoi apply` from the next prompt.

### What happens on first apply

1. **`run_once_before_10-import-gpg-keys`** — imports GPG private
   keys into the local keyring via `gpg --import`
2. **`run_once_before_20-deploy-ssh-keys`** — writes SSH key files
   to `~/.ssh/` with correct permissions (skips if files exist)
3. **`~/.ssh/config`** — generated from host entries in chezmoi.toml
4. **`run_onchange_after_generate-authorized-keys`** — concatenates
   deployed `.pub` files into `~/.ssh/authorized_keys` (re-runs
   automatically when SSH key configuration changes)
5. **`run_onchange_after_50-install-mise-tools`** — runs `mise install`
   to install declared tools (re-runs when mise config changes)
6. **`run_onchange_after_60-clone-ghq-repos`** — bulk-clones
   repositories for configured GitHub accounts via ghq (re-runs
   when ghq clone configuration changes; see
   [ghq-workflow.md](./ghq-workflow.md))
7. **`run_onchange_after_70-deploy-env-files`** — deploys `.env`
   files from the secret manager into cloned project directories
   (re-runs when env deploy configuration or secret content changes)

### Re-running import scripts

The `run_once_before` scripts only execute once (tracked in chezmoi
state). To force a re-run:

```bash
chezmoi state delete-bucket --bucket=scriptState
chezmoi apply
```

## Running without a secret manager

Set `manager = "none"` to skip all secret retrieval. You can
manually place GPG keys and SSH files, then run `chezmoi apply`
for the remaining configuration.

## Local file storage

Set `manager = "local"` to read secrets from a local directory
instead of an external secret manager. This is useful for
air-gapped machines or environments where cloud storage is
prohibited.

### Directory structure

Secrets are organized as `<local_dir>/<item>/<param>`, where
`<item>` matches the `item` field in `chezmoi.toml` and `<param>`
is determined by the template being called:

```txt
~/.config/chezmoi/secrets/         # default local_dir
├── gpg-personal/
│   └── private.asc                # GPG private key (armored)
├── ssh-personal/
│   ├── private                    # SSH private key (PEM/OpenSSH)
│   └── public                     # SSH public key
├── github-pat/
│   └── password                   # GitHub PAT (single value)
└── myapp-env/
    └── .env                       # .env file content
```

**Mapping rules:**

| Template                | Parameter                          | File read                        |
| ----------------------- | ---------------------------------- | -------------------------------- |
| `get-secret`            | `field` (e.g., `"password"`)       | `<local_dir>/<item>/password`    |
| `get-secret-attachment` | `filename` (e.g., `"private.asc"`) | `<local_dir>/<item>/private.asc` |
| `get-ssh-key`           | `type` (`"private"` or `"public"`) | `<local_dir>/<item>/private`     |

### Configuration

```toml
[data.secret]
manager = "local"
local_dir = "~/.config/chezmoi/secrets"  # optional; this is the default

# Item names are subdirectory names within local_dir
[data.secret.gpg.personal]
item = "gpg-personal"

[data.secret.ssh.keys.personal]
item = "ssh-personal"
filename = "id_ed25519_personal"

[data.secret.ssh.hosts.github-personal]
hostname = "github.com"
user = "git"
identity = "id_ed25519_personal"

[data.ghq.clone.personal]
owner = "alice"
token_item = "github-pat"
```

### Setup steps

1. Create the secrets directory:

   ```bash
   mkdir -p ~/.config/chezmoi/secrets
   chmod 700 ~/.config/chezmoi/secrets
   ```

2. Populate with your secrets:

   ```bash
   # GPG key
   mkdir -p ~/.config/chezmoi/secrets/gpg-personal
   gpg --export-secret-keys --armor KEY_ID \
     > ~/.config/chezmoi/secrets/gpg-personal/private.asc

   # SSH key pair
   mkdir -p ~/.config/chezmoi/secrets/ssh-personal
   cp ~/.ssh/id_ed25519 ~/.config/chezmoi/secrets/ssh-personal/private
   cp ~/.ssh/id_ed25519.pub ~/.config/chezmoi/secrets/ssh-personal/public

   # GitHub PAT
   mkdir -p ~/.config/chezmoi/secrets/github-pat
   echo -n 'ghp_xxxxxxxxxxxx' > ~/.config/chezmoi/secrets/github-pat/password

   # Global secret file (e.g., AWS credentials)
   mkdir -p ~/.config/chezmoi/secrets/aws-credentials
   cp ~/.aws/credentials ~/.config/chezmoi/secrets/aws-credentials/credentials
   ```

3. Set restrictive permissions:

   ```bash
   chmod -R go-rwx ~/.config/chezmoi/secrets
   ```

   On Windows (PowerShell, no admin required):

   ```powershell
   & {
     $ErrorActionPreference = 'Stop'
     $dir = "$env:USERPROFILE\.config\chezmoi\secrets"
     $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
     $acl = New-Object System.Security.AccessControl.DirectorySecurity
     $acl.SetAccessRuleProtection($true, $false)
     $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
           $me, 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
     $target = New-Object System.IO.DirectoryInfo $dir
     if ($PSVersionTable.PSEdition -eq 'Core') {
       [System.IO.FileSystemAclExtensions]::SetAccessControl($target, $acl)
     } else {
       $target.SetAccessControl($acl)
     }
     function Reset-ChildAcl($parent) {
       foreach ($item in Get-ChildItem -LiteralPath $parent -Force) {
         if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
           continue
         }
         icacls $item.FullName /reset /q | Out-Null
         if ($LASTEXITCODE -ne 0) { $item.FullName }
         if ($item.PSIsContainer) { Reset-ChildAcl $item.FullName }
       }
     }
     $failed = @(Reset-ChildAcl $dir)
     if ($failed) { throw "Not reset: $($failed -join ', ')" }
   }
   ```

   This leaves only your account on the directory, and makes everything
   already in it inherit that. It replaces the directory's ACL in one
   write, and only then resets the files, so they never pick up wider
   permissions. It skips symbolic links and junctions, whose targets may
   be outside the directory; `icacls /reset /t` would follow a junction.
   If it ends with an error, the directory is not yet private: fix the cause
   and run it again before `chezmoi apply`.

4. Run `chezmoi apply` as normal.

### Security recommendations

- The local secrets directory contains **plaintext files**. Encryption
  is your responsibility.
- Consider placing secrets on an encrypted partition (LUKS, FileVault,
  BitLocker, VeraCrypt).
- Ensure `local_dir` is excluded from backups and version control.
- Add `secrets/` to your global gitignore if `local_dir` is under
  `~/.config/chezmoi/`.
- If a configured file is missing, `chezmoi apply` fails immediately
  with a clear error — no partial or empty secrets are deployed.

## Deploying user-global secret files

You can deploy secret files from the secret manager to arbitrary
home-relative paths. This is useful for credentials that live outside
project repositories, such as `~/.aws/credentials`,
`~/.docker/config.json`, `~/.npmrc`, or `~/.kube/config`.

Store each file as an **attachment** on a secret manager item. The
deployment script creates parent directories with restrictive
permissions and writes the file with mode `600` (Linux/macOS) or
user-only ACL (Windows).

### Configuring secret file deployment

Edit `~/.config/chezmoi/chezmoi.toml`:

```toml
[data.secret.files.aws-credentials]
item = "AWS Credentials"
target = ".aws/credentials"
attachment = "credentials"

[data.secret.files.docker-auth]
item = "Docker Registry Auth"
target = ".docker/config.json"
attachment = "config.json"

[data.secret.files.npmrc]
item = "npm Registry Token"
target = ".npmrc"
```

See
[chezmoi.toml Configuration Reference](chezmoi-toml-reference.md#secret-files-datasecretfileslabel)
for the full field list, types, and defaults.

### Path requirements

- Paths must be **relative** to `$HOME` (no leading `/`)
- Paths must use **forward slashes** (`/`) — even on Windows
- Paths must **not** contain `..` (path traversal is rejected)
- Parent directories are created automatically with mode `700`

### Storing files in Bitwarden

1. Create any item type (Secure Note recommended) in Bitwarden
2. Name it descriptively (e.g., `AWS Credentials`)
3. Attach the credentials file (e.g., `credentials`)
4. Use the attachment filename as `attachment` in the config

### Security notes

- Files are deployed with **mode 600** (Linux/macOS) or **user-only
  ACL** (Windows) — no admin elevation required
- Parent directories are created with **mode 700** / user-only ACL
- Secret content is embedded in the rendered chezmoi script at
  `chezmoi apply` time (same as .env deployment). The script files
  themselves are not persisted to disk after execution
- The feature is designed for **text-based** secret files. Binary
  files are not supported
- The attachment may end with or without a final newline; the deployed
  file ends the same way
- When `secret.manager` is `"none"`, the script skips entirely —
  no files are created or overwritten

### Re-deploying secret files

The `run_onchange_after` script re-runs when the **rendered script
content** changes (i.e., when secret data or config changes). To
force re-deployment:

```bash
chezmoi state delete-bucket --bucket=scriptState
chezmoi apply
```

## Deploying .env files to projects

You can deploy `.env` files from the secret manager into cloned
project directories. Store each `.env` file as an **attachment** on
a secret manager item. The deployment script runs after ghq clone
and writes the file with restrictive permissions (mode `600`).

### Storing .env files in Bitwarden

1. Create a **Secure Note** (or any item type) in Bitwarden
2. Name it descriptively (e.g., `MyApp - .env`)
3. Add the `.env` file as an **attachment**
4. The attachment filename should match the target (e.g., `.env`)

### Configuring .env deployment

Edit `~/.config/chezmoi/chezmoi.toml`:

```toml
# Label is user-defined; repo is the ghq-style path
[data.env.deploy.myapp-env]
repo = "github.com/your-user/myapp"
item = "MyApp - .env"

# Deploy a second .env to the same project
[data.env.deploy.myapp-env-local]
repo = "github.com/your-user/myapp"
item = "MyApp - .env.local"
filename = ".env.local"

# Deploy to a subdirectory
[data.env.deploy.myapp-api-env]
repo = "github.com/your-user/myapp"
item = "MyApp API - .env"
subpath = "packages/api"
```

See
[chezmoi.toml Configuration Reference](chezmoi-toml-reference.md#env-deployment-dataenvdeploylabel)
for the full field list, types, and defaults.

### Security notes

- Files are deployed with **mode 600** (Linux/macOS) or **user-only
  ACL** (Windows) — no admin elevation required
- The script warns if `.gitignore` in the target project does not
  list the target filename; verify before committing
- Secret content is never logged; only filenames and status are shown
- The attachment may end with or without a final newline; the deployed
  file ends the same way
- The script is a `run_onchange_after` template — it re-runs
  automatically when secret content or configuration changes

### Re-deploying .env files

The `run_onchange_after` script re-runs when the **rendered script
content** changes (i.e., when secret data or config changes). To
force re-deployment:

```bash
chezmoi state delete-bucket --bucket=scriptState
chezmoi apply
```

## 1Password configuration

Use `op://` URIs as item identifiers:

```toml
[data.secret]
manager = "onepassword"

[data.secret.gpg.personal]
item = "op://Private/GPG Key - Personal"

[data.secret.ssh.keys.personal]
item = "Private/SSH Key - Personal"
filename = "id_ed25519_personal"
```

For SSH keys, create a **SSH Key** item in 1Password. The deploy
script reads the `private key` and `public key` fields via
`op://` URIs automatically.

Authenticate with `eval $(op signin)` before `chezmoi apply`.

## KeePassXC configuration

Use KeePassXC entry paths as item identifiers:

```toml
[data.secret]
manager = "keepassxc"

[data.secret.gpg.personal]
item = "/Keys/GPG Key - Personal"

[data.secret.ssh.keys.personal]
item = "/Keys/SSH Key - Personal"
filename = "id_ed25519_personal"
```

For SSH keys, store the private and public key content as named
attributes `privateKey` and `publicKey` on the KeePassXC entry.

> **Note:** For KeePassXC GPG key attachments, store the key
> content as a named attribute (base64-encoded if binary). The
> attribute name must match the `filename` parameter.

## Troubleshooting deployment status

After every `chezmoi apply`, a one-line digest summarizes the state of
all configured deploy targets:

```text
secret-status: OK 11 / DRIFT 1 / WARN 1 / MISSING 0 / UNKNOWN 1 (total 14)
```

For a full breakdown, run the standalone command at any time:

```bash
secret-status            # colored table (Linux/macOS)
secret-status --summary  # one-line digest only
secret-status --json     # machine-readable JSON
secret-status --no-color # plain text
```

```powershell
secret-status.ps1            # colored table (Windows)
secret-status.ps1 -Summary
secret-status.ps1 -Json
secret-status.ps1 -NoColor
```

Both commands read a manifest rendered by `chezmoi apply` at
`~/.config/chezmoi/secret-deploy-manifest.json` (mode 600), so they
work even when `mise` / `ghq` are not on `PATH`.

### Status taxonomy

| Status | Meaning |
| --- | --- |
| `OK` | Target is present, has the expected mode/ACL, (for GPG) the fingerprint is in the keyring, and (when a deploy fingerprint is recorded) the file content still matches what was last deployed. |
| `DRIFT` | Target is present with the correct mode but the SHA-256 of its content no longer matches the fingerprint recorded by the last deploy. Typically caused by a manual edit or by answering `s` (skip) at a chezmoi `has changed since chezmoi last wrote it` prompt. Re-deploy with `chezmoi apply --force` to overwrite, or accept the local edit by re-recording the state (delete the entry from `~/.config/chezmoi/secret-deploy-state.json` and re-run `chezmoi apply`). |
| `WARN` | Target is present but with the wrong permissions, or `.gitignore` is missing the env filename, or the SSH host alias is missing the expected `IdentityFile`. Takes precedence over `DRIFT`. |
| `MISSING` | Target is configured but not deployed. Re-run `chezmoi apply` after fixing the secret-manager entry. |
| `UNKNOWN` | The check could not run — e.g., `gpg`/`ssh` are not on `PATH`, the manifest lacks an expected fingerprint, or `ghq root` could not be resolved. |

### Listing DRIFT/MISSING/UNKNOWN details

The colored table view shows the per-row note for every non-`OK`
row, but it can be hard to spot a single offender among dozens of
green rows. Filter the JSON output with `jq` (bash) or
`Where-Object` (pwsh) to list only the rows that need attention:

```bash
secret-status --json | jq '.rows[] | select(.status != "OK")'
secret-status --json | jq -r '.rows[] | select(.status=="DRIFT") | "\(.target)\t\(.note)"'
```

```powershell
secret-status.ps1 -Json | ConvertFrom-Json |
  Select-Object -ExpandProperty rows |
  Where-Object status -ne 'OK' |
  Format-Table status, label, target, note
```

The deploy-state file at
`~/.config/chezmoi/secret-deploy-state.json` (mode 600) records the
SHA-256 fingerprint, mode, and timestamp of every secret the deploy
scripts wrote. It is rewritten on every successful deploy and is
safe to delete at any time — the next `chezmoi apply` re-seeds it,
and `secret-status` simply skips DRIFT detection for paths that
have no recorded fingerprint.

### Exit codes

- `0` — every row is `OK`.
- `1` — at least one `DRIFT`, `WARN`, `MISSING`, or `UNKNOWN` row.
- `2` — the manifest is missing or unreadable. Re-run `chezmoi apply`.

### Known limitations

- **Freshness against the secret manager is not checked.**
  `DRIFT` tells you the file changed *after* deploy, but it cannot
  tell you whether the Bitwarden / 1Password / KeePassXC entry has
  been rotated upstream. Re-run `chezmoi apply` to refresh content
  from the manager.
- **SSH keys are skip-if-exists.** The deploy script does not overwrite
  `~/.ssh/<filename>` when it already exists. If you rotate a key in
  the secret manager, delete the local file before running
  `chezmoi apply`.
- **Windows mode check uses ACLs.** `WARN: ACL allows non-owners`
  appears when an ACE other than the current user, `Administrators`,
  or `SYSTEM` has access. Other heuristics (group, integrity level)
  are not inspected.
