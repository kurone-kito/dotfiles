---
type: guide
title: AI tooling strategy
description: Explains why this repository prioritizes GitHub Copilot for AI tooling and how its instruction-file layers relate to each other.
---

# AI tooling strategy

This repository currently prioritizes GitHub Copilot because it
provides the best latency and workflow fit for day-to-day vibe coding
in this repository.

## Canonical guidance

- [.github/copilot-instructions.md](../.github/copilot-instructions.md)
  is the canonical, fully detailed AI guide. Keep it complete enough
  for GitHub Copilot CLI and VS Code Copilot Chat.
- [AGENTS.md](../AGENTS.md) is a Codex compatibility entry point. It
  must stay self-contained for the rules that Codex needs immediately,
  then point to the canonical Copilot guide for the remaining detail.
- [CLAUDE.md](../CLAUDE.md) is a Claude Code compatibility entry point
  with the same role.
- [GEMINI.md](../GEMINI.md) is a Gemini CLI compatibility entry point
  with the same role.

## User-global instructions

In addition to the project-level layer above, this repository ships
a **user-global** instructions layer via chezmoi. Deployed text comes
from the shared template `home/.chezmoitemplates/ai-agent-user-global`,
and each per-agent `*.tmpl` calls it.

| Agent              | Chezmoi source                                                          | Deployed to                                                                 |
| ------------------ | ----------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| GitHub Copilot CLI | `home/dot_copilot/copilot-instructions.md.tmpl`                         | `~/.copilot/copilot-instructions.md`                                        |
| Codex CLI          | `home/dot_codex/AGENTS.md.tmpl`                                         | `~/.codex/AGENTS.md`                                                        |
| Claude Code        | `home/dot_claude/CLAUDE.md.tmpl`                                        | `~/.claude/CLAUDE.md`                                                       |
| Gemini CLI         | `home/dot_gemini/GEMINI.md.tmpl`                                        | `~/.gemini/GEMINI.md`                                                       |
| Antigravity CLI    | `home/dot_gemini/GEMINI.md.tmpl` and `home/dot_gemini/AGENTS.md`        | `~/.gemini/GEMINI.md` (shared body) and `~/.gemini/AGENTS.md` (pointer)     |
| OpenCode           | `home/dot_config/opencode/AGENTS.md.tmpl`                               | `~/.config/opencode/AGENTS.md`                                              |
| Grok Build         | `home/dot_grok/AGENTS.md.tmpl`                                          | `~/.grok/AGENTS.md`                                                         |

Grok Build has a dedicated source, `home/dot_grok/AGENTS.md.tmpl`, which
renders `~/.grok/AGENTS.md`. Its `[compat.claude]` layer, enabled by default
(<https://github.com/xai-org/grok-build/blob/main/crates/codegen/xai-grok-pager/docs/user-guide/05-configuration.md>),
scans `~/.claude/CLAUDE*.md`, which `home/dot_claude/CLAUDE.md.tmpl`
deploys, so it inherits the Claude Code baseline. See roadmap #491.

**IDD entry**: the Claude, Codex, Copilot CLI, Gemini, Grok Build and extended
OpenCode renders carry the IDD activation entry in a managed block, followed by
a link to `docs/idd-user-global-reimport.md`. Claude imports the deployed
`entry.md` with `@`. The other five carry a copy of the vendored text, which a
re-import updates together with the payload. The compact OpenCode render carries
only its routing section. Cursor CLI documents no file-based global instruction
file, so it is not wired. Grok Build reads the Claude file through its
`[compat.claude]` layer, but whether Grok follows the `@` import inside that
file is not verified. Grok Build also reads its own `~/.grok/AGENTS.md`, so the
entry text can load twice. The operator records `grok inspect` after `chezmoi
apply` to check this (issue #753). In the Codex, Copilot CLI, Gemini, and
extended OpenCode renders, the link line and the deployment note sit outside
the managed block, so uninstalling the payload leaves them behind. The Grok
render has only the managed block. The installer also writes
OpenCode's `opencode.json` instructions when OpenCode is
selected, which is its default, and for extended OpenCode users that loads the
entry twice. This setup therefore passes `--harness claude,codex`, which leaves
`opencode.json` unwritten.

**IDD payload**: the upstream installer owns `~/.local/share/idd-skill`, its
`receipt.json`, and the `issue-authoring` and `idd-spec-audit` skill directories
under `~/.claude/skills` and `~/.agents/skills`. Chezmoi manages none of them.
When the pin in `.github/idd/user-global-source.json` changes, `chezmoi apply`
runs `scripts/install-idd-skill-user-global.mjs` against the live home (owner
decision 3 on roadmap #781). The managed blocks above stay in the chezmoi
templates: they equal what the installer would write, so it keeps them and does
not record them. The script moves copies that an earlier chezmoi source deployed
to `~/.local/state/dotfiles/idd-skill-aside/` and deletes nothing. With
`--fresh`, it does the same with a payload that the installer keeps refusing. It
never binds a session. When activation reports `binding-required`, the agent
runs `idd-onboard --distribution bind`, which this setup deploys to
`~/.local/bin`.

**Precedence rule**: project-level instructions always take
precedence over the user-global file. Each shared-template body opens
with an explicit deference paragraph stating this rule. The
Antigravity pointer at `home/dot_gemini/AGENTS.md` does not repeat
that paragraph; it only points at `~/.gemini/GEMINI.md`.

Edit the shared template for cross-agent changes. Edit a single
`.tmpl` only for agent-specific wording.

## OpenCode instruction profiles

`data.opencode.extendedInstructions` in `chezmoi.toml` selects the
OpenCode user-global profile. It defaults to `false`, which deploys
compact instructions intended as a practical target for 2–4B models.
Set it to `true` to deploy the full shared instructions; this option may
suit users choosing 12–20B models. These ranges are heuristics, not
guarantees of context sufficiency, instruction following, or reliable
tool use.

When synchronizing user-global guidance, preserve the compact default
and full opt-in. Verify absent/false and true OpenCode renderings, and
confirm that two spans stay identical in the extended OpenCode rendering
and in every other agent's rendering: the commit rules (from the
`## Commit rules` heading up to the SSH key discovery step) and the
closing text (from the unsigned-commit step to the last line). Text that
an agent's own template adds around the shared template does not count.
`tests/bash/opencode-instruction-profiles.bats` checks both spans.

The user-global layer is repository-independent and intentionally
smaller than the canonical `.github/copilot-instructions.md`. It
carries four sections available in any repository: Conversation
(language matching and autonomous/pause behavior), Commit rules
(Conventional Commits format and the bounded signing fallback
ladder), Coding standards, and Guardrails.

## Change policy

- Prefer preserving existing Copilot behavior over abstracting too
  early.
- Duplicate only the minimum guidance needed for non-Copilot agents to
  act safely and predictably.
- Edit the shared template for cross-agent changes. Edit one `.tmpl`
  only for agent-specific wording.
- When a rule uses a Copilot-specific feature name, document the
  underlying intent so other agents can map it to their own interaction
  model.

## Maintenance notes

- Treat this file as a human-facing strategy note, not as the primary
  instruction file for any agent.
- When updating AI guidance, review `README.md`,
  `.github/copilot-instructions.md`, `AGENTS.md`, `CLAUDE.md`,
  `GEMINI.md`, `home/.chezmoitemplates/ai-agent-user-global`, and the
  user-global sources under `home/dot_copilot/`, `home/dot_codex/`,
  `home/dot_claude/`, `home/dot_gemini/`, `home/dot_grok/`, and
  `home/dot_config/opencode/` together. Those sources are `.tmpl`
  files, the OpenCode compact template under `home/.chezmoitemplates/`,
  and `home/dot_gemini/AGENTS.md`. Preserve OpenCode's compact default
  and extended opt-in, and verify both OpenCode renders plus the shared
  spans of the peer-agent renders (see
  [OpenCode instruction profiles](#opencode-instruction-profiles)).
