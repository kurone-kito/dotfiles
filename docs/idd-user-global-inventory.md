---
type: reference
title: IDD User-Global Install Inventory
description: Records the paths the idd-skill v0.18.0 user-global installer writes, captured from one isolated installer run at commit b2752028, as the reference for the v0.18.0 payload vendoring and re-import.
tags: [user-global, install, inventory, idd]
---

# IDD User-Global Install Inventory

This page records what the upstream `idd-skill` v0.18.0 user-global
installer writes. The list below is the captured output of one installer run
at commit `b2752028e7ca3c1397138b58556cfc5883364164`, in a disposable HOME.
The [run record](#run-record) gives the conditions and the checks. The
re-import issue (#675) uses this page as its reference. It is not the chezmoi
source, and it does not change any
chezmoi template under `home/`.

## Source

| Item                    | Value                                                                                               |
| ----------------------- | --------------------------------------------------------------------------------------------------- |
| Repository              | `kurone-kito/idd-skill`                                                                             |
| Tag                     | `v0.18.0` (annotated tag object `2842fd970d5b30c3a2d33153d8009870af575cb2`)                           |
| Commit                  | `b2752028e7ca3c1397138b58556cfc5883364164`                                                          |
| Archive                 | `https://codeload.github.com/kurone-kito/idd-skill/tar.gz/b2752028e7ca3c1397138b58556cfc5883364164` |
| Archive size and digest | 12,922,532 bytes; SHA-256 `b77fb78d9a0d1f94b24e86303f2efb6b4b422ff7820f3ea41da07e1e771162c0`       |

Sources read: `src/scripts/user-global-install.mts` (the skill dispatcher
writes and the payload file list); `src/scripts/distribution-selection.mts`
(`renderSkillDispatcher`); `audit/sync-manifest.json` (`userGlobalInstallerPayloads`);
`idd-template/user-global/skill-entry.md`; `docs/user-global-install.md` (the
Windows and preconditions text); and the `skills/` trees, which are the
dispatcher inputs.

## Run record

Conditions of the run:

- The archive named in [Source](#source) was downloaded and checked against
  its SHA-256 digest. It was unpacked into a fresh, empty scratch directory,
  and the installer was run from that tree. No other command from the archive
  was run.
- `HOME` was `<run-home>`, the `home/` directory under a fresh `mktemp -d`
  directory. `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_CACHE_HOME`, and
  `XDG_STATE_HOME` were `<run-home>/.config`, `<run-home>/.local/share`,
  `<run-home>/.cache`, and `<run-home>/.local/state`, which are the default
  locations under that HOME. `CODEX_HOME` was unset. The environment was
  cleared with `env -i`, and `PATH` held Node.js 24.23.0 and the system
  directories. No chezmoi command was run.
- The operator's real home directory was not used. Before and after the run,
  its install roots and the three entry-file paths were recorded (existence,
  and for the files also size and SHA-256), and none of them changed.

The command, as run in each step (`$UPSTREAM` is the unpacked tree,
`$RUN_HOME` is `<run-home>`, and `$NODE_BIN` is the `bin` directory of
Node.js 24.23.0). It was run from a scratch directory outside both trees:

```sh
env -i HOME="$RUN_HOME" PATH="$NODE_BIN:/usr/bin:/bin" \
  XDG_CONFIG_HOME="$RUN_HOME/.config" XDG_DATA_HOME="$RUN_HOME/.local/share" \
  XDG_CACHE_HOME="$RUN_HOME/.cache" XDG_STATE_HOME="$RUN_HOME/.local/state" \
  node "$UPSTREAM/scripts/idd-onboard.mjs" --install-user-global
```

Step 1, empty HOME. The command was first run against an empty `<run-home>`.
It exited 1 and wrote nothing. Its stderr, with the run directory written as
`<run-home>`, was:

```text
idd-onboard: refuse: install refused before any write; nothing was written: the parent <run-home>/.local/share of <run-home>/.local/share/idd-skill does not exist, and the installer does not create it; nothing was written; the parent <run-home>/.claude of <run-home>/.claude/skills does not exist, and the installer does not create it; nothing was written; the parent <run-home>/.agents of <run-home>/.agents/skills does not exist, and the installer does not create it; nothing was written; <run-home>/.config/opencode does not exist, and its parent chain is incomplete; the installer creates a harness directory only as a leaf whose parent exists; nothing was written
```

Step 2, preconditions. The message names three missing parents,
`<run-home>/.local/share`, `<run-home>/.claude`, and `<run-home>/.agents`. It
reports `<run-home>/.config/opencode` as having an incomplete parent chain.
The four parent directories, including `<run-home>/.config`, were then created
with `mkdir -p`. The `mkdir -p` also created `<run-home>/.local`, the parent of
`<run-home>/.local/share`. Nothing else was created before the run.

Step 3, install. The same command exited 0 and wrote nothing to stderr. Its
stdout had 101 lines beginning with `create`, one per receipt entry, with the
`current` link among them. It then printed the helper-install hints,
`npm install -g @kurone-kito/idd-skill@0.18.0` and
`pnpm add -g @kurone-kito/idd-skill@0.18.0`. The installer prints these hints
but does not run them.

Checks on the run:

- The sorted relative paths under `<run-home>`, taken with the `find` command
  in [Checking a later run](#checking-a-later-run), are identical to the list
  in this page: 102 lines, no difference. The list includes `receipt.json`,
  which the receipt does not list.
- The receipt is version 1 and has 101 entries: 23 directories, 77 files, and
  one link. The three entry files are recorded as `file`.
- `current` is a symbolic link whose target is the absolute path
  `<run-home>/.local/share/idd-skill/0.18.0`.
- The 70 payload files are byte-identical, by SHA-256, to the files under
  `home/dot_local/share/idd-skill/0.18.0` in this repository, which is the
  vendored copy of the release payload. The mapping uses chezmoi source names.
- The four skill `SKILL.md` files are byte-identical to the dispatchers this
  repository renders from the upstream sources with `renderSkillDispatcher`.
  Both skill roots hold `issue-authoring/SKILL.md` with SHA-256
  `5d7b9586308a1f18f65e3ffc0b816e8ed8b34c32dc9490f2be65f644f76a6da9`, and
  `idd-spec-audit/SKILL.md` with SHA-256
  `8886c13d466c46e486b104e41979f5d8d8454110b66b84bfa4e029945fc6ac60`.
- `.claude/CLAUDE.md` holds the managed block with the `@` import line.
  `.codex/AGENTS.md` holds the managed block around the entry text, byte for
  byte. `.config/opencode/opencode.json` has the three-line form.

## Assumptions

The list holds only when all of the following are true before the run:

- `$HOME` is a [qualified root](#preconditions-for-an-isolated-home), and the
  directories under [Preconditions](#preconditions-for-an-isolated-home) exist.
- `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, and `CODEX_HOME` are unset, are not
  qualified roots, or are set to the default locations under `HOME`, so the
  defaults apply. The run set the XDG variables to the default locations
  under its HOME, which gives the same layout.
- The harness list is the default: all three harnesses, `claude`, `codex`,
  and `opencode`.
- No entry file, data root, skill root, `.codex/`, `.config/opencode/`,
  or skill file exists yet.

An existing entry file is edited rather than created. The receipt then
records it as `managed-block` or `json-instruction`, not as `file`.

Chezmoi overlap: this repository's `home/dot_claude/CLAUDE.md.tmpl` and
`home/dot_codex/AGENTS.md.tmpl` render `~/.claude/CLAUDE.md` and
`~/.codex/AGENTS.md`. On a machine where chezmoi has applied them, the
installer adds one managed block to each file and does not create them.
OpenCode's entry is `opencode.json`, so the `AGENTS.md` that
`home/dot_config/opencode/AGENTS.md.tmpl` renders is not an installer target.

## Preconditions for an isolated HOME

- On POSIX, a *qualified root* is an absolute path that does not start with
  `//`, after any surrounding whitespace is removed. `HOME` must be a
  qualified root. Each of `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, and `CODEX_HOME`
  counts only when it is a qualified root; otherwise the default under `HOME`
  applies.
- These directories must already exist. The installer never creates the
  directory above the data root, a skill root, or a harness directory. It
  creates the data root, the two skill roots, and each missing directory
  below them, with one non-recursive mkdir at a time, parents first. A
  missing parent refuses the whole run before any write:
  - `$HOME/.local/share`, the parent of the data root, so `$HOME/.local`
    must exist too;
  - `$HOME/.claude`, the parent of the Claude skill root, required even when
    only Codex CLI is selected;
  - `$HOME/.agents`, the parent of the agent skill root, required even when
    only Claude Code is selected;
  - `$HOME/.config`, the parent of the OpenCode directory, required whenever
    OpenCode is selected, which is the default.
- An empty `HOME` is therefore not enough, as the empty-HOME step of the
  [run record](#run-record) shows. The installer creates
  `.local/share/idd-skill/`, `.claude/skills/`, `.agents/skills/`, `.codex/`,
  and `.config/opencode/` itself.
- If `XDG_DATA_HOME` is a qualified root, that value itself must exist,
  because it is the parent of the data root. If `XDG_CONFIG_HOME` is a
  qualified root and OpenCode is selected, that value itself must exist,
  as the parent of the OpenCode directory. If `CODEX_HOME` is a qualified
  root and Codex CLI is selected, its parent must exist. This page assumes
  all three are unset, are not qualified roots, or are set to the default
  locations under `HOME`, as in the run. The upstream statement is in
  [`docs/user-global-install.md`](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/docs/user-global-install.md#preconditions).

The table below gives each root and harness directory that the run uses, and
the parent directories above them. The other directories the run creates are
listed in [Sorted path list](#sorted-path-list). The installer creates a
harness directory only as a leaf whose parent exists. So `.codex/` is created
under `$HOME`, and `.config/opencode/` is created under `.config/`. `.claude/`
is the exception: it is also the parent of the Claude skill root, so a missing
`.claude/` refuses the run and is never created. The rows assume the default
harness list (see [Assumptions](#assumptions)).

| Directory (relative to `$HOME`) | Before the run                                     | Created by the run          |
| ------------------------------- | -------------------------------------------------- | --------------------------- |
| `.local/`                       | Must exist                                         | No                          |
| `.local/share/`                 | Must exist                                         | No                          |
| `.local/share/idd-skill/`       | Absent                                             | Yes, the data root          |
| `.claude/`                      | Must exist, as the parent of the Claude skill root | No                          |
| `.claude/skills/`               | Absent                                             | Yes, the Claude skill root  |
| `.agents/`                      | Must exist, as the parent of the agent skill root  | No                          |
| `.agents/skills/`               | Absent                                             | Yes, the agent skill root   |
| `.config/`                      | Must exist when OpenCode is selected               | No                          |
| `.codex/`                       | Absent                                             | Yes, as a harness directory |
| `.config/opencode/`             | Absent                                             | Yes, as a harness directory |

## What the installer writes

| Item           | Location (relative to `$HOME`)                                                                             | Kind                                            |
| -------------- | ---------------------------------------------------------------------------------------------------------- | ----------------------------------------------- |
| Data root      | `.local/share/idd-skill/`                                                                                  | directory, created                              |
| Payload        | `.local/share/idd-skill/0.18.0/` and the 70 files under it                                                 | directories and files, created                  |
| Current link   | `.local/share/idd-skill/current`, a symbolic link to the absolute path `$HOME/.local/share/idd-skill/0.18.0` | symbolic link, created                          |
| Receipt        | `.local/share/idd-skill/receipt.json`                                                                      | file, installer artifact                        |
| Claude skills  | `.claude/skills/` with `issue-authoring/` and `idd-spec-audit/`                                            | directories and files, created                  |
| Agent skills   | `.agents/skills/` with `issue-authoring/` and `idd-spec-audit/`                                            | directories and files, created                  |
| Claude entry   | `.claude/CLAUDE.md`                                                                                        | file, created                                   |
| Codex entry    | `.codex/AGENTS.md`                                                                                         | file, created, and directory `.codex/` created  |
| OpenCode entry | `.config/opencode/opencode.json`                                                                           | file, created, and directory `.config/opencode/` created |

- `$XDG_DATA_HOME` replaces `.local/share`, `$CODEX_HOME` replaces `.codex`,
  and `$XDG_CONFIG_HOME` replaces `.config`, each when it is a qualified root.
- A fresh install records each entry file as a whole file. The receipt lists
  every created path except `receipt.json` itself.
- The installer does not copy `scripts/` helpers.

## Payload

The payload is the 70 files under `.local/share/idd-skill/0.18.0/` in the run.
They were byte-identical to the vendored copy in
`home/dot_local/share/idd-skill/0.18.0`, through chezmoi source names,
before issue 782.
Relative to the previous pinned release, the payload gains
`docs/idd-worktree-setup.md` and `user-global/skill-entry.md`, so it is 70 files,
not 68.

- It includes `.github/instructions/lite/` (11 files), and `user-global/`,
  which holds `entry.md` and `skill-entry.md`.
- It contains no `scripts/` directory. Three shell files sit under
  `.githooks/` (`_idd-worktree-guard.sh`, `pre-commit`, `pre-push`), so the
  precise statement is "no `scripts/` directory".
- `receipt.json` is written by the installer and is not part of the payload.
  It is an installer artifact, not a chezmoi target.

## Entry-file contents

The gated entry text is `<data root>/current/user-global/entry.md`. Each
entry file is created whole when it does not exist, and the receipt records
it as `file`.

- `.claude/CLAUDE.md` holds one managed block: the begin marker
  `<!-- idd-skill:user-global:begin -->`, then the line
  `@<HOME>/.local/share/idd-skill/current/user-global/entry.md`, then the end
  marker `<!-- idd-skill:user-global:end -->`.
- `.codex/AGENTS.md` holds the same two markers around the text of
  `user-global/entry.md`.
- `.config/opencode/opencode.json` is written as this document, with a final
  newline:

```json
{
  "instructions": ["<HOME>/.local/share/idd-skill/current/user-global/entry.md"]
}
```

When the file already exists, the installer edits it in place. A Markdown
file gets its managed block added or replaced. `opencode.json` gets one
string in its `instructions` array. The receipt then records
`managed-block` or `json-instruction`.

## Windows

The upstream page `docs/user-global-install.md` at this commit says that on
Windows, `HOME` and every other declared root must be a drive-letter or UNC
qualified path. The account must also be allowed to create directory symbolic
links (Developer Mode or an elevated token), because install publishes
`current` with `symlinkSync`. The installer uses a Windows no-follow open for
exclusive creates and for ordinary single-link reads. This run was not made on
Windows.

## What the 102 paths are

- Payload: the 70 files of the payload, described in [Payload](#payload).
- Skill trees: one installer-written `SKILL.md` for each skill in each of the
  two skill roots, `issue-authoring/` and `idd-spec-audit/`. That is 4 files.
  The v0.18.0 installer writes a dispatcher in place of the full skill bundle,
  so no `references/` directory is created. The previous pinned release wrote
  12 skill files per run instead.
  The four `references/` files are retained, not installer output. They are
  `issue-authoring/references/contract.md`,
  `issue-authoring/references/draft-patterns.md`,
  `issue-authoring/references/workflow-boundary.md`, and
  `idd-spec-audit/references/report-template.md`. Each remains under both
  `.claude/skills/` and `.agents/skills/` in the chezmoi source
  (`home/dot_claude/skills/` and `home/dot_agents/skills/`). The run starts
  with no skill files, so the run list does not contain them.
- Other files: `CLAUDE.md`, `AGENTS.md`, and `opencode.json` in their harness
  directories, the `current` link, and `receipt.json` in the data root. That
  is 5 entries.
- Directories: every directory the run creates. The data root and its
  `0.18.0/` version directory, plus 13 payload subdirectories, make 15. Each
  skill root holds 3 (itself and its two skill directories), so both roots
  make 6. The harness directories `.codex/` and `.config/opencode/` make 2.
  That is 23 directories.

Totals: 70 + 4 + 5 = 79 files and links, and 23 directories, so the list has
102 paths. The receipt has 101 entries (77 files, one link, and 23
directories), and `receipt.json`, which the receipt does not list, makes 102.
Sorting uses `LC_ALL=C` (byte order), as in the command in
[Checking a later run](#checking-a-later-run).

## Sorted path list

This is the captured output of the run in the [run record](#run-record). The
paths are relative to `<run-home>`. One path is on each line. A trailing `/`
marks a directory. The `current` entry is a symbolic link. `receipt.json` and
the three entry files are regular files.

```text
.agents/skills/
.agents/skills/idd-spec-audit/
.agents/skills/idd-spec-audit/SKILL.md
.agents/skills/issue-authoring/
.agents/skills/issue-authoring/SKILL.md
.claude/CLAUDE.md
.claude/skills/
.claude/skills/idd-spec-audit/
.claude/skills/idd-spec-audit/SKILL.md
.claude/skills/issue-authoring/
.claude/skills/issue-authoring/SKILL.md
.codex/
.codex/AGENTS.md
.config/opencode/
.config/opencode/opencode.json
.local/share/idd-skill/
.local/share/idd-skill/0.18.0/
.local/share/idd-skill/0.18.0/.cspell.config.yml
.local/share/idd-skill/0.18.0/.githooks/
.local/share/idd-skill/0.18.0/.githooks/_idd-worktree-guard.sh
.local/share/idd-skill/0.18.0/.githooks/pre-commit
.local/share/idd-skill/0.18.0/.githooks/pre-push
.local/share/idd-skill/0.18.0/.github/
.local/share/idd-skill/0.18.0/.github/idd/
.local/share/idd-skill/0.18.0/.github/idd/config.example.jsonc
.local/share/idd-skill/0.18.0/.github/idd/config.json
.local/share/idd-skill/0.18.0/.github/instructions/
.local/share/idd-skill/0.18.0/.github/instructions/idd-advisory-wait.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-ci.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-claim.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-discover.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-merge-handoff.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-merge.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-orchestrator.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-overview-appendix.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-overview-core.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-pr-submit.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-pre-merge.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-resume-stall.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-resume.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-review-fix.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-review-snapshot.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-review-triage.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-roadmap-audit.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-suitability.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/idd-work.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-advisory-wait-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-ci-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-claim-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-merge-handoff-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-pr-submit-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-pre-merge-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-resume-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-resume-stall-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-review-fix-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-review-snapshot-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/instructions/lite/idd-work-lite.instructions.md
.local/share/idd-skill/0.18.0/.github/workflows/
.local/share/idd-skill/0.18.0/.github/workflows/post-merge-cleanup.yml
.local/share/idd-skill/0.18.0/.markdownlint-cli2.yaml
.local/share/idd-skill/0.18.0/.markdownlint.yml
.local/share/idd-skill/0.18.0/docs/
.local/share/idd-skill/0.18.0/docs/concepts.md
.local/share/idd-skill/0.18.0/docs/customization.md
.local/share/idd-skill/0.18.0/docs/getting-started.md
.local/share/idd-skill/0.18.0/docs/global-only-profile.md
.local/share/idd-skill/0.18.0/docs/idd-advisory-wait-shell-fallback.md
.local/share/idd-skill/0.18.0/docs/idd-autonomy-contract.md
.local/share/idd-skill/0.18.0/docs/idd-comment-minimization.md
.local/share/idd-skill/0.18.0/docs/idd-concept-ownership.md
.local/share/idd-skill/0.18.0/docs/idd-design-rationale.md
.local/share/idd-skill/0.18.0/docs/idd-helper-scripts.md
.local/share/idd-skill/0.18.0/docs/idd-resume-detail.md
.local/share/idd-skill/0.18.0/docs/idd-review-policy-profiles.md
.local/share/idd-skill/0.18.0/docs/idd-workflow.md
.local/share/idd-skill/0.18.0/docs/idd-worktree-setup.md
.local/share/idd-skill/0.18.0/docs/index.md
.local/share/idd-skill/0.18.0/docs/onboarding/
.local/share/idd-skill/0.18.0/docs/onboarding/agent-entry-and-verification.md
.local/share/idd-skill/0.18.0/docs/onboarding/issue-mediated-bootstrap.md
.local/share/idd-skill/0.18.0/docs/onboarding/optional-host-setup.md
.local/share/idd-skill/0.18.0/docs/onboarding/placeholders.md
.local/share/idd-skill/0.18.0/docs/onboarding/policy-decisions.md
.local/share/idd-skill/0.18.0/docs/onboarding/project-tuning.md
.local/share/idd-skill/0.18.0/docs/onboarding/template-distribution.md
.local/share/idd-skill/0.18.0/docs/permissions.md
.local/share/idd-skill/0.18.0/docs/policy-constants.md
.local/share/idd-skill/0.18.0/docs/reference.md
.local/share/idd-skill/0.18.0/profiles/
.local/share/idd-skill/0.18.0/profiles/README.md
.local/share/idd-skill/0.18.0/profiles/external-bot/
.local/share/idd-skill/0.18.0/profiles/external-bot/README.md
.local/share/idd-skill/0.18.0/profiles/human-required/
.local/share/idd-skill/0.18.0/profiles/human-required/README.md
.local/share/idd-skill/0.18.0/profiles/no-advisory/
.local/share/idd-skill/0.18.0/profiles/no-advisory/README.md
.local/share/idd-skill/0.18.0/user-global/
.local/share/idd-skill/0.18.0/user-global/entry.md
.local/share/idd-skill/0.18.0/user-global/skill-entry.md
.local/share/idd-skill/current
.local/share/idd-skill/receipt.json
```

The output should equal the list above line for line. The receipt should list
the same paths except `receipt.json` itself.

## Checking a later run

To repeat the capture, first create an empty `RUN_HOME` (for example with
`mktemp -d`). Then create the four parent directories that the
[Preconditions](#preconditions-for-an-isolated-home) section names, with
`mkdir -p`, which also creates `$HOME/.local`. Then run the command from the
[run record](#run-record) from a checkout of the upstream commit. Finally, list
the created paths with GNU `find` from the same HOME:

```sh
cd "$RUN_HOME" && find .local/share/idd-skill .claude/skills \
  .agents/skills .codex .config/opencode .claude/CLAUDE.md \
  \( -type d -printf '%p/\n' \) -o -printf '%p\n' | LC_ALL=C sort
```

The output should equal the list above line for line. The receipt should list
the same paths except `receipt.json` itself.
