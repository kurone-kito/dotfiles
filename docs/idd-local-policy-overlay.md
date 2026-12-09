---
type: reference
title: Repository-specific IDD policy overlay
description: Records local IDD behavior and its disposition against the installed upstream instruction set.
tags: [idd, policy, customization]
---

# Repository-specific IDD policy overlay

This document keeps dotfiles-specific IDD behavior visible
independently of the copied instruction tree. Active entry files follow
the `idd-activation` result and its `instructionsRoot` first. This
overlay records repository policy and comparison results. A row marked
upstream-equivalent relies on v0.18.0; a retained row remains a dotfiles
rule until a separate reviewed change retires it.

Retained rows bind every IDD run in this repository, even though the
vendored v0.18.0 payload does not enforce them. Apply each retained row as
written here. The root `CLAUDE.md` and [docs/idd-workflow.md](idd-workflow.md)
route IDD work to this overlay.

The local copies of the instruction and skill trees that earlier revisions
kept under `.github/instructions/` and `.claude/skills/` were removed by issue
680. The vendored payload they came from was
`home/dot_local/share/idd-skill/0.17.0/`, and the active routing comes from
the `idd-activation` result.

[IDD advisory-gate runbook](idd-advisory-gate-runbook.md)

## Pinned comparison and inventory

The inventory below is historical. Its "Local file" paths were removed by

issue 680 and no longer exist. The table records what was compared before that

removal, so treat each path as a retired reference, not a current file.

The local comparison pins upstream v0.14.0 at
`ae16f497434a5023dfaa28f965fc2af92ebf055d` and v0.17.0 at
previous pin `77befdd4030757464bed7f31c7dfe6d0a404a18b`. For each tracked local
instruction or skill file, the source path and materialization mode
come from that tag's `audit/sync-manifest.json`. The `(exact)` and
`(concreted)` labels below describe the manifest's materialization mode,
not whether the current local file's content matches the pinned source.
Concrete replacements were applied before comparing content.

The inventory recorded **35 tracked files** before issue 680 removed
them. The issue-authoring report
template matches both materialized sources. The merge-handoff file
matches v0.14.0; its v0.17.0 differences are recorded below. All other
local changes are assigned to the divergence rows, including unmarked
subordinate paragraphs in the same sections. The file-to-source map
follows:

| Local file | v0.14.0 source (manifest mode) | v0.17.0 source (manifest mode) | Local behavior disposition |
| --- | --- | --- | --- |
| .claude/skills/idd-spec-audit/SKILL.md | skills/idd-spec-audit/SKILL.md (exact) | skills/idd-spec-audit/SKILL.md (exact) | See **installed-bundle-reference-routing** |
| .claude/skills/idd-spec-audit/references/report-template.md | skills/idd-spec-audit/references/report-template.md (exact) | skills/idd-spec-audit/references/report-template.md (exact) | Materialized content matches both pinned sources. |
| .claude/skills/issue-authoring/SKILL.md | skills/issue-authoring/SKILL.md (exact) | skills/issue-authoring/SKILL.md (exact) | See **explicit-human-release**, **helper-profile-ephemeral-npx**, **installed-bundle-reference-routing** |
| .claude/skills/issue-authoring/references/contract.md | skills/issue-authoring/references/contract.md (exact) | skills/issue-authoring/references/contract.md (exact) | See **explicit-human-release**, **helper-profile-ephemeral-npx**, **installed-bundle-reference-routing**, **session-offset-direct-index**, **subagent-process-cleanup** |
| .claude/skills/issue-authoring/references/draft-patterns.md | skills/issue-authoring/references/draft-patterns.md (exact) | skills/issue-authoring/references/draft-patterns.md (exact) | See **helper-profile-ephemeral-npx** |
| .claude/skills/issue-authoring/references/workflow-boundary.md | skills/issue-authoring/references/workflow-boundary.md (exact) | skills/issue-authoring/references/workflow-boundary.md (exact) | See **explicit-human-release**, **helper-profile-ephemeral-npx** |
| .github/instructions/idd-advisory-wait.instructions.md | idd-template/.github/instructions/idd-advisory-wait.instructions.md (exact) | idd-template/.github/instructions/idd-advisory-wait.instructions.md (exact) | See **advisory-response-schema** |
| .github/instructions/idd-ci.instructions.md | idd-template/.github/instructions/idd-ci.instructions.md (exact) | idd-template/.github/instructions/idd-ci.instructions.md (exact) | See **local-pr-target-ci-provenance**, **master-branch**, **reviewed-v014-safety-corrections** |
| .github/instructions/idd-claim.instructions.md | idd-template/.github/instructions/idd-claim.instructions.md (exact) | idd-template/.github/instructions/idd-claim.instructions.md (exact) | See **helper-profile-ephemeral-npx**, **reviewed-v014-safety-corrections** |
| .github/instructions/idd-discover.instructions.md | idd-template/.github/instructions/idd-discover.instructions.md (concreted) | idd-template/.github/instructions/idd-discover.instructions.md (concreted) | See **cross-roadmap-discovery**, **explicit-target-parked-check**, **helper-profile-ephemeral-npx**, **needs-triage-label**, **reviewed-v014-safety-corrections**, **session-offset-direct-index** |
| .github/instructions/idd-merge-handoff.instructions.md | idd-template/.github/instructions/idd-merge-handoff.instructions.md (exact) | idd-template/.github/instructions/idd-merge-handoff.instructions.md (exact) | Local content differs from v0.17.0; see the [unmarked merge-handoff delta](#unmarked-merge-handoff-delta). |
| .github/instructions/idd-merge.instructions.md | idd-template/.github/instructions/idd-merge.instructions.md (exact) | idd-template/.github/instructions/idd-merge.instructions.md (exact) | See **post-switch-ancestry-reset-guard** (F2 reset superseded; post-remediation F3 review-currency recheck retained), **reviewed-v014-safety-corrections** |
| .github/instructions/idd-overview-appendix.instructions.md | idd-template/.github/instructions/idd-overview-appendix.instructions.md (concreted) | idd-template/.github/instructions/idd-overview-appendix.instructions.md (concreted) | See **master-branch**, **signing-ladder** |
| .github/instructions/idd-overview-core.instructions.md | idd-template/.github/instructions/idd-overview-core.instructions.md (concreted) | idd-template/.github/instructions/idd-overview-core.instructions.md (concreted) | See **master-branch**, **queued-validation-commands** |
| .github/instructions/idd-pr-submit.instructions.md | idd-template/.github/instructions/idd-pr-submit.instructions.md (exact) | idd-template/.github/instructions/idd-pr-submit.instructions.md (exact) | See **explicit-human-release**, **reviewed-v014-safety-corrections** |
| .github/instructions/idd-pre-merge.instructions.md | idd-template/.github/instructions/idd-pre-merge.instructions.md (exact) | idd-template/.github/instructions/idd-pre-merge.instructions.md (exact) | See **post-switch-ancestry-reset-guard** (F2 reattachment/reset clause) |
| .github/instructions/idd-resume-stall.instructions.md | idd-template/.github/instructions/idd-resume-stall.instructions.md (exact) | idd-template/.github/instructions/idd-resume-stall.instructions.md (exact) | See **helper-profile-ephemeral-npx** |
| .github/instructions/idd-resume.instructions.md | idd-template/.github/instructions/idd-resume.instructions.md (exact) | idd-template/.github/instructions/idd-resume.instructions.md (exact) | See **helper-profile-ephemeral-npx**, **reviewed-v014-safety-corrections** |
| .github/instructions/idd-review-fix.instructions.md | idd-template/.github/instructions/idd-review-fix.instructions.md (exact) | idd-template/.github/instructions/idd-review-fix.instructions.md (exact) | See **reviewed-v014-safety-corrections** |
| .github/instructions/idd-review-snapshot.instructions.md | idd-template/.github/instructions/idd-review-snapshot.instructions.md (exact) | idd-template/.github/instructions/idd-review-snapshot.instructions.md (exact) | See **e1-stale-recovery-cap-route**, **helper-profile-ephemeral-npx**, **local-pr-target-ci-provenance**, **reviewed-v014-safety-corrections** |
| .github/instructions/idd-review-triage.instructions.md | idd-template/.github/instructions/idd-review-triage.instructions.md (concreted) | idd-template/.github/instructions/idd-review-triage.instructions.md (concreted) | See **explicit-human-release**, **review-triage-usercontent-reconstruction** |
| .github/instructions/idd-roadmap-audit.instructions.md | idd-template/.github/instructions/idd-roadmap-audit.instructions.md (concreted) | idd-template/.github/instructions/idd-roadmap-audit.instructions.md (concreted) | See **helper-profile-ephemeral-npx**, **reviewed-v014-safety-corrections** |
| .github/instructions/idd-suitability.instructions.md | idd-template/.github/instructions/idd-suitability.instructions.md (concreted) | idd-template/.github/instructions/idd-suitability.instructions.md (concreted) | See **blocked-by-human-staleness**, **reviewed-v014-safety-corrections** |
| .github/instructions/idd-work.instructions.md | idd-template/.github/instructions/idd-work.instructions.md (concreted) | idd-template/.github/instructions/idd-work.instructions.md (concreted) | See **master-branch**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-advisory-wait-lite.instructions.md | idd-template/.github/instructions/lite/idd-advisory-wait-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-advisory-wait-lite.instructions.md (exact) | See **advisory-response-schema**, **e1-stale-recovery-cap-route**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-ci-lite.instructions.md | idd-template/.github/instructions/lite/idd-ci-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-ci-lite.instructions.md (exact) | See **local-pr-target-ci-provenance**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-claim-lite.instructions.md | idd-template/.github/instructions/lite/idd-claim-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-claim-lite.instructions.md (exact) | See **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-merge-handoff-lite.instructions.md | idd-template/.github/instructions/lite/idd-merge-handoff-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-merge-handoff-lite.instructions.md (exact) | See **master-branch**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-pr-submit-lite.instructions.md | idd-template/.github/instructions/lite/idd-pr-submit-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-pr-submit-lite.instructions.md (exact) | See **explicit-human-release**, **master-branch**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-pre-merge-lite.instructions.md | idd-template/.github/instructions/lite/idd-pre-merge-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-pre-merge-lite.instructions.md (exact) | See **helper-profile-ephemeral-npx**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-resume-lite.instructions.md | idd-template/.github/instructions/lite/idd-resume-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-resume-lite.instructions.md (exact) | See **master-branch**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-resume-stall-lite.instructions.md | idd-template/.github/instructions/lite/idd-resume-stall-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-resume-stall-lite.instructions.md (exact) | See **helper-profile-ephemeral-npx**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-review-fix-lite.instructions.md | idd-template/.github/instructions/lite/idd-review-fix-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-review-fix-lite.instructions.md (exact) | See **master-branch**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-review-snapshot-lite.instructions.md | idd-template/.github/instructions/lite/idd-review-snapshot-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-review-snapshot-lite.instructions.md (exact) | See **e1-stale-recovery-cap-route**, **lite-e1-advisory-outcome-deferral**, **local-pr-target-ci-provenance**, **reviewed-v014-safety-corrections** |
| .github/instructions/lite/idd-work-lite.instructions.md | idd-template/.github/instructions/lite/idd-work-lite.instructions.md (exact) | idd-template/.github/instructions/lite/idd-work-lite.instructions.md (exact) | See **master-branch** |

The v0.18.0 upstream template tree still contains
`claim-orchestrator.instructions.md` and `idd-orchestrator.instructions.md`;
neither belongs to this legacy repo-local inventory, and #679 imports neither.
The vendored v0.18.0 user-global payload
(`home/dot_local/share/idd-skill/0.18.0/dot_github/instructions/`) includes
`idd-orchestrator.instructions.md` and omits
`claim-orchestrator.instructions.md`. Its `idd-claim.instructions.md` names
`idd-orchestrator.instructions.md`, not the companion, so the vendored claim
file requires no companion. The v0.17.0 payload had named the companion, and
that gap does not apply to the selected payload. The retained stop rule still
applies to any selected `instructionsRoot` whose `idd-claim.instructions.md`
names a companion that is absent from that same root: stop before dispatching
a worker; continue in the current session or stop and report the missing
companion. Do not switch instruction roots manually. Fan-out can resume only
after a new activation selects a root that contains the required file.

## Unmarked merge-handoff delta

The local merge-handoff file is byte-identical to v0.14.0. It differs
from v0.17.0 at the pinned source path
`idd-template/.github/instructions/idd-merge-handoff.instructions.md`:

- **Retain the local F2.5 claim gate.** Before a mutation in F2.5, the
  active claim must use this session's claim ID. With no active claim,
  continue only through the configured `separate_merge_agent` actor
  path or `fully_autonomous_merge` policy path; stop on every other
  path. Keep this gate as a repository safety rule.
- **Apply the decision-rule-touch note while the local file is
  active.** A touched waiver decision-rule file
  (`waiver.decisionRuleFilesTouched: true`) is not itself a stop. A
  ready F2 verdict clears only the advisory gate and leaves merge-policy
  routing to decide; an unready verdict holds. When activation routes to
  the v0.18.0 payload, its own F2.5 file supplies this behavior.
- **Treat the remaining wording differences as editorial only after
  review.** The local v0.14.0 wording and the v0.18.0 wording differ in
  places. Those differences are editorial unless a separate review says
  otherwise. The v0.18.0 step 2 policy-resolution wording must be reviewed on
  its own before this bullet is relied on.

## Unmarked advisory-wait outcome delta

The repo-local full and lite advisory-wait files list five helper
outcomes. The v0.18.0 instructions add `DISPOSITION_NEEDED` and route
E14 back to E6 for cited-item dispositions or a review acknowledgement
for an unreadable review. This is separate from the 24-field
`advisory-response-schema` divergence below. Do not preserve the narrower
local outcome list as repository policy; the active instruction root
must resolve to the v0.18.0 payload before the legacy local instruction
tree is retired.

## Divergence disposition crosswalk

The register contains 25 distinct slugs. The [detailed Divergence
Register](idd-policy.md#divergence-register) retains each description,
marker site, and introduction history. This crosswalk identifies whether
v0.18.0 supplies the behavior or dotfiles retains it.

| Slug | v0.18.0 comparison | Retirement disposition |
| --- | --- | --- |
| advisory-response-schema | Full and lite advisory-wait instructions list all 24 required schema fields: [full](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-advisory-wait.instructions.md) and [lite](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/lite/idd-advisory-wait-lite.instructions.md). | For this required-field rule, runtime behavior is upstream-equivalent. The separate outcome-enum delta is described above. Keep the local fixture and Bats regression check as repository test coverage. |
| helper-profile-ephemeral-npx | v0.18.0 supports the profile family, but cannot supply this repository's chosen package spec, pin, and command resolution. | Retain the configured ephemeral-npx profile in [IDD config](../.github/idd/config.json) and its [helper command guide](idd-helper-scripts.md). |
| installed-bundle-reference-routing | The upstream companion's source-repository links do not describe this repository's installed-bundle layout. | Retain guidance that resolves references from the installed .claude/skills/ bundle and target repository documentation. |
| local-docs-index | No upstream counterpart for dotfiles-authored documentation pages. | Retain the local-page supplement in docs/index.md; it is repository navigation, not imported instruction content. |
| local-pr-target-ci-provenance | No equivalent gate was found in the v0.18.0 instruction files for event type, actor type, exact PR association, and reviewed-head SHA. | Retain the exact provenance checks in the local CI/review rules and workflow. |
| cross-roadmap-discovery | v0.18.0 implements --all-roadmaps, legacy roots, and union-of-leaves traversal in [Discover](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-discover.instructions.md). | Upstream-equivalent; no overlay behavior needs to be copied. |
| lite-e1-advisory-outcome-deferral | v0.18.0 routes incomplete E1 through E14/E15 and returns through E1 in [lite review snapshot](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/lite/idd-review-snapshot-lite.instructions.md), with the outcome table in [lite advisory wait](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/lite/idd-advisory-wait-lite.instructions.md). | Upstream-equivalent. |
| reviewed-v014-safety-corrections | This is a compound set: v0.18.0 supplies many corrections, but not every stricter dotfiles gate. See the clause-by-clause table below. | Retain only the residual local safeguards listed below; rely on cited v0.18.0 clauses for adopted behavior. |
| explicit-target-parked-check | v0.18.0 A0-T checks target labels and readiness but does not apply --parked-issues membership to a direct non-roadmap target. | Retain the fail-closed direct-target parked check. For a non-roadmap explicit target, read the parked-issue list (`idd-provider-outage-park --parked-issues`) before claiming; a target listed in `parkedIssues` stops without claiming. A failed or malformed read, or `parkedIssuesComplete: false`, is a terminal stop for that target, and the candidate set is never widened on such a result. v0.18.0 skips only listed issues when `parkedIssuesComplete: false`, so an unlisted parked issue can still be picked there. |
| e1-stale-recovery-cap-route | v0.18.0 full and lite E1 preconditions both honor capExhaustedRoute: [full](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-review-snapshot.instructions.md) and [lite](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/lite/idd-review-snapshot-lite.instructions.md). | Upstream-equivalent. |
| explicit-human-release | v0.18.0 retains the narrow defer-source auto-release exception in the [authoring contract](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/.claude/skills/issue-authoring/references/contract.md): a single non-roadmap follow-up whose body carried the defer-source marker at Stage 1 publication. v0.18.0 also records standing-approval releases as opt-in records in the same contract. This repository's `.github/idd/config.json` configures no standing approval. | Retain dotfiles' stricter rule: every held set still requires an explicit human release request. The upstream exception and the standing-approval records do not change this repository policy. |
| master-branch | Upstream uses a configurable development/default-branch placeholder. | Retain master as this repository's configured integration branch; do not replace it with the upstream default. |
| needs-triage-label | No v0.18.0 equivalent for this repository's status:needs-triage Discover exclusion. | Retain the exclusion: an open issue labeled `status:needs-triage` is not ready work. A0-O, A0-T, and A3 must treat it as not startable and must not claim it, so human reports that have not been rewritten are not claimed. The label appears nowhere in the vendored payload, so this row is the only rule that enforces it. |
| onboarding-doc-trim | The two placeholder/policy pages remain upstream documentation; the local copies are intentionally excluded because substitution corrupts them. | Retain the exclusion and link to the pinned upstream pages; do not restore self-corrupt local copies during import retirement. |
| signing-ladder | v0.18.0 names the same three tiers in its [helper documentation](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/docs/idd-helper-scripts.md): the repository's configured signing, then a configured fallback signer, then unsigned. Upstream does not limit the fallback to project-blessed SSH aliases. | Retain the signing ladder in the root and Copilot guidance, including project-blessed SSH aliases and bounded attempts. |
| vendored-file-header | The upstream script body is equivalent, but the source header describes an absent local build step. | Retain the repository-correct header on scripts/minimize-superseded-markers.mjs; it is outside the imported instruction tree. |
| worktree-guard-wiring-note | v0.18.0's [customization guide](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/docs/customization.md) and [optional host setup](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/docs/onboarding/optional-host-setup.md) describe both shipped hooks and the core.hooksPath step. | Upstream-equivalent; no separate overlay rule is needed. |
| review-triage-usercontent-reconstruction | v0.18.0 requires complete userContentEdits pagination and treats each diff as the full post-edit body in [review triage](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-review-triage.instructions.md). | Upstream-equivalent. |
| blocked-by-human-staleness | No equivalent to this repository's label-strip automation workaround. | Retain the requirement for a maintainer approval actor's explicit blocker-resolution comment; label removal or an unrelated comment does not reset staleness. |
| post-switch-ancestry-reset-guard (reattachment/reset clause) | v0.18.0's F2 route uses guarded fast-forward and explicitly forbids reset in [pre-merge](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-pre-merge.instructions.md). | Superseded by the safer upstream no-reset route; the local reset-specific guard need not be carried forward. |
| post-switch-ancestry-reset-guard (post-remediation F3 review-currency clause) | v0.18.0 fetches review activity before re-running D3.5/D3.7, but does not repeat the activity/HEAD comparison and unresolved-actionable count after those checks or any remediation. | Retain the final F3 review-currency gate in the active local merge instructions: after D3.5/D3.7 and any remediation, re-fetch the PR HEAD and full E1 activity universe, compare them with the carried F2 snapshot, and recompute unresolved actionable threads. Return to E1 if HEAD or review currency changed, or any actionable thread remains; merge only after the repeated claim and advisory checks pass. |
| subagent-process-cleanup | v0.18.0 asks a subagent to end its own background processes but does not specify a safe identity mechanism. | Retain the stronger shared-host rule below: terminate only processes started by that agent via recorded PID/process group; never by name or command pattern. |
| session-offset-direct-index | v0.18.0 specifies direct index selection for multi-entry tie bands in [Discover](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-discover.instructions.md). | Upstream-equivalent. |
| instruction-size-limits-not-enforced | Upstream documents instruction size budgets; dotfiles intentionally does not enforce the per-file/bundle limits. | Retain the repository's recorded non-enforcement decision in [policy constants](policy-constants.md); do not imply upstream enforces the local choice. |
| advisory-trigger-pull-request-target-only | The v0.18.0 template does not impose dotfiles' workflow-trigger restriction. | Retain pull_request_target-only advisory polling and its provenance requirements in policy constants and the local workflow. |
| queued-validation-commands | Upstream has no dotfiles Pueue queue wrapper. | Retain the queue wrappers in [IDD config](../.github/idd/config.json) and [Pueue validation guide](pueue-validation-queue.md); full validation remains queued. |

### Clause-level disposition for v0.14 safety corrections

| Local correction | v0.18.0 disposition |
| --- | --- |
| Reject lock takeover after the claim has been released. | Upstream-equivalent: [claim verification](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-claim.instructions.md) rejects a released-claim route. |
| Avoid duplicate claim markers on continuation and forced-handoff activation. | Upstream-equivalent: [claim execution](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-claim.instructions.md) distinguishes continuation from fresh activation. |
| Check authoring holds before and after the first forced-handoff activation. | Upstream-equivalent: [handoff claim verification](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-claim.instructions.md) checks the current hold around nonce verification. |
| Require a verified same-session claim before posting a hold comment on a closed issue. | **Retain**. The v0.18.0 closed-issue route says to post a hold but does not bind that write to this session's verified claim. |
| Stop Discover before selection when parked-issue enumeration is incomplete. | **Retain**. v0.18.0 allows unlisted candidates through when parkedIssuesComplete: false; dotfiles fails closed before ranking. |
| Hold issue-only closure and unknown worktree states. | Upstream-equivalent for the hold/stop route: [Resume](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-resume.instructions.md) stops on issue-only closure and occupied, unreadable, or unknown worktrees. The same-session write gate above remains local. |
| Repeat the stale-takeover worktree gate immediately before writing. | Upstream-equivalent: [Claim](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-claim.instructions.md) rechecks the candidate and [Resume](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-resume.instructions.md) treats occupied/unreadable/unknown worktrees as a stop. |
| Enforce roadmap issue-author approval. | Upstream-equivalent: [A3.5](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-discover.instructions.md) applies the gate to explicit targets and roadmap candidates. |
| Restrict claimless F2 to no-closing-issue or a valid bootstrap PR. | Upstream-equivalent: [Pre-merge](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-pre-merge.instructions.md) allows only those claimless cases. |
| Define lite advisory routes for every outcome and keep AW1's proven-head path distinct from AW3 elapsed-window satisfaction. | Upstream-equivalent: [Lite advisory outcomes](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/lite/idd-advisory-wait-lite.instructions.md) and [lite E1](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/lite/idd-review-snapshot-lite.instructions.md) separate these routes. |
| Apply the scored-floor filter before tie-breaking, then effort/overlap ordering, with session-offset as the final direct pick. | Upstream-equivalent: [Discover selection](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-discover.instructions.md) and the session-offset-direct-index row above. |
| Skip session-offset rotation only when disabled or the band is a singleton. | Upstream-equivalent: [Discover selection](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-discover.instructions.md) preserves the remaining tie-breakers in those cases. |
| Preserve validator status when output is piped. | Upstream-equivalent: [Project commands](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-overview-core.instructions.md) and the lite work/submit files require pipefail or PIPESTATUS[0]. |
| Apply merge-capable actor and resume-condition checks in the full workflow. | Upstream-equivalent: [Merge handoff](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-merge-handoff.instructions.md). |
| Route CI outcomes by required-check state and policy. | Upstream-equivalent: [CI interpretation](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-ci.instructions.md). |
| Make every F4 submodule inspection fail the probe on status, stash, ref, or detached-HEAD errors. | Upstream-equivalent: [F4 cleanup](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-merge.instructions.md) uses a fail-propagating command chain. |
| Lock shared-clone F4 fetch, switch/fast-forward, removal, and local branch deletion. | Upstream-equivalent: [F4 cleanup](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-merge.instructions.md) and the clone-scoped lock contract. |
| Keep the active claim in the digest until every closing issue is confirmed closed. | Upstream-equivalent: [F4 digest order](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-merge.instructions.md) releases only after closure confirmation. |
| Require matching head repository plus inheritable branch for own-PR exceptions. | **Retain**. The local rule binds both repository identity and claim branch; no equivalent conjunction appears in the v0.18.0 instruction contract. |
| Compare asynchronous closing-keyword age to GitHub's server Date, not the local clock. | **Retain**. The v0.18.0 instructions have no equivalent server-Date comparison for this closing-keyword decision. |
| Keep convergence recovery that has not been promoted and is held by the rerun budget on hold; do not bypass per-run budgets with --refresh-latest. | **Retain**. v0.18.0 offers a --refresh-latest recovery route for selected withheld instances; dotfiles' tighter per-run cap remains the policy. |
| Route deferred E1 snapshots through E14 before E15 when advisory coverage is not current, then return to E1 before F1/F2. | Upstream-equivalent: [lite E1](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/lite/idd-review-snapshot-lite.instructions.md) says E14 first when both are pending and returns to E1 before F1/F2. |

## Retained shared-host process rule

When a critique or review agent starts background work, it may stop
only processes it started and identified by a recorded PID or process
group. Never stop processes by name, working directory, or command-line
pattern (`pkill`, `killall`, or `pgrep -f ... | xargs kill`). `pgrep -P`
may enumerate children of a recorded PID. The only daemon exception is
the bounded signing procedure's `gpgconf --kill gpg-agent`. This rule
also applies to reviewer prompts used by the installed issue-authoring
companion.

## Scope boundary

This overlay preserves non-equivalent IDD behavior for future
local-import retirement. #679 left the imported files in place. #680
removed the duplicate copies, so each retained row is now compared with
the pinned upstream payload, not with a local file. Re-evaluate a retained row
only after a new source comparison and an explicit repository policy
decision.

## Known residual: self-referential allowlist (#681)

The required advisory producer moved from
`.github/workflows/idd-advisory-convergence.yml` to
`.github/workflows/dotfiles-idd-advisory-convergence.yml`, which the
global-only profile needs. The pinned v0.17.0 helper still names the former
path in two places, and a change to the renamed producer has both gaps:

- Trigger-file list. `resolveSelfReferentialTriggerFiles` in the
  `advisory-convergence` module lists the former path and not the new one.
  The helper's stale-waiver computation therefore does not treat a change to
  the new producer file as self-referential here. The local self-waiver job's
  own allowlist does name the new path.
- Run-path expectation. `ADVISORY_CONVERGENCE_WORKFLOW_PATH` in the same module
  is the former path, and the auto-waiver validation compares a marker run's
  workflow path with it. The renamed producer's runs therefore fail that
  comparison closed. A self-referential auto-waiver cannot be validated in this
  repository, so such a PR stays blocked until a maintainer resolves it.

The gaps are upstream-owned, and this repository does not edit the vendored
payload. Revisit both when a later idd-skill release updates the helper.

## Project commands

These repository-owned command rows moved here from the removed local
overview (#680). `.github/idd/config.json` `commands` remains the
machine-readable source; the table is the human-readable mirror.

When a phase names a command set, run the corresponding commands.
**Adapt this section for other projects.**

If `.github/idd/config.json` exists and validates against the canonical
schema at
<https://kurone-kito.github.io/idd-skill/schemas/policy.schema.json>, its `commands`
object overrides the table below. Policy fields such as
`skipIssueAuthorApprovalGate` and `maintainerApprovalActorPolicy` are
the recorded machine-readable policy. Absent values keep the gate
enabled and default approval actors to
`owners-and-maintainers-only`.

<!-- dotfiles-divergence: queued-validation-commands -->
<!-- dprint-ignore-start -->
| Name | Commands |
| --- | --- |
| **fix-validate** | `scripts/with-pueue.sh scripts/run-fix-validate.sh` |
| **pre-push-validate** | `scripts/with-pueue.sh scripts/run-validate.sh` |
| **post-fix-validate** | `scripts/with-pueue.sh scripts/run-validate.sh` |
| **install-deps** | `git submodule update --init --recursive` |
| **issue-scope** | `roadmap-first` |
| **orphan-first-policy** | `none` |
<!-- dprint-ignore-end -->

Non-shell rows are settings, not commands.

`pre-push-validate` omits auto-fix. If lint fails, run
**fix-validate**, commit, then re-run **pre-push-validate**.

If **fix-validate**/**post-fix-validate** changes files, stage and
commit before any push, rebase, or step needing a clean tree.

`install-deps` must be idempotent: re-running it in fresh, reused, or
recreated worktrees must not need manual cleanup or leave unexpected
tracked changes.

Judge a command-set run by exit status; when piping, check
`${PIPESTATUS[0]}` or `pipefail` because filters can't prove success
(#3139).

**Tool availability**: run commands only when tools exist. For Node.js,
prefer project scripts. Resolve IDD helper commands through the selected
helper-runtime profile in `docs/idd-helper-scripts.md`; never fall back to
an unpinned `npx <tool>` invocation. For other Node.js tools, use a local
lockfile-pinned dependency when available. If a required validator named
in a command set (such as `markdownlint-cli2` or `cspell`) is unavailable,
report validation as incomplete and stop for guidance; do not substitute
`true`. For unrelated optional tools, use `true` when absent.

## F4 removal of worktrees with populated submodules

### Upstream texts and scope of the conflict

The pinned v0.18.0 helper documentation describes the populated-submodule
hold in `docs/idd-helper-scripts.md`, section **F4 worktree and branch cleanup
(steps 4 to 6)**, `submodule-worktree` row:

> Hold. The worktree holds a populated submodule. Nothing was removed. The F4
> session preserves that content outside the worktree by hand. The operator
> then runs `git -C <issue-worktree-path> submodule deinit --all` with the
> worktree still registered, and the helper is rerun.

In `docs/idd-helper-scripts.md`, section **F4 branch-failure routes**,
**Submodule removal (step 5, issue #2016)**, it says:

> `git worktree remove --force` is a manual operator action only, outside F4,
> and it unregisters the path, so the helper cannot finish afterward
> (`idd-merge.instructions.md`).

The generic recovery route in `docs/idd-helper-scripts.md`, section **Local
worktree recovery**, says:

> Then `git worktree remove` (retrying `--force` only after a submodule-removal
> failure or a dirty removal failure with a freshly verified unmerged fallback)

The F4-specific `docs/idd-resume-detail.md`, section **F4 Head Proof**, says:

> A forced removal is not an F4 route: it unregisters the path, so the proof
> dry run and this helper cannot finish afterward. The F4 session never runs
> `git worktree remove --force`.

The pinned v0.18.0 `.github/instructions/idd-merge.instructions.md`, section
**F4 — Cleanup**, step 5, further says:

> The helper never passes `--force`, and the F4 session never runs `git
> worktree remove --force`.

The F4-specific texts (the second and fourth quotes and `idd-merge` step 5) say
that the F4 session itself never forces worktree removal; the second quote
describes force as a manual operator action outside F4. The generic Local
worktree recovery text separately allows an operator retry after specified
failures and a freshly verified unmerged fallback. These texts do not conflict
on that actor boundary. The unresolved applicability question is whether that
generic recovery route may be used after F4 step 5 refuses a populated
submodule. The populated-submodule hold directs deinitialization and a helper
rerun but does not address that separate route. Upstream
kurone-kito/idd-skill#5426 recorded option 2 on 2026-12-01: the F4 helper moves
the worktree-private `modules` directory itself in step 5, and no forced removal
is used for this hold. The generic route therefore does not apply to the
populated-submodule hold. kurone-kito/idd-skill#5426 closed on 2026-12-02. Its
fix is kurone-kito/idd-skill pull request #5436, which closes issue #5434 and
was merged as commit `248246666` on 2026-12-02. That commit is in tag `v0.19.0`.
This repository's pin is v0.18.0 (`b2752028e7ca3c1397138b58556cfc5883364164`),
which does not contain it, so the populated-submodule hold stays a hold until
the pin moves.

### Prior observations and git-only reproduction

On PR #695 (issue #694), a local F4 run held at `submodule-worktree`, then the
helper's step 5 refused removal with `worktree-remove-refused` after
deinitialization. Git reported:

```text
fatal: working trees containing submodules cannot be moved or removed
```

The helper did not retry with `--force`. This local output was not recorded on
GitHub; the F4 comment and digest on issue #694 record only the end state. The
populated submodules were the four bats helpers under `tests/bash/helpers/`.
The same refusal was seen on issue #682 (PR #693) on 2026-10-29 and was not
recorded in a repository document.

A git-only reproduction was run from the primary worktree, without a claim or
pull request. After `git fetch origin`, the disposable worktree was created
from `origin/master`, its submodules were initialized, and
`git submodule deinit --all` completed while it remained registered. The last
two command outputs were:

```text
$ git worktree remove ../dotfiles.repro-f4-submodule
fatal: working trees containing submodules cannot be moved or removed

$ git -C ../dotfiles.repro-f4-submodule ls-files -s | grep '^160000'
160000 dc1aa63fbca9f51f63caf5a80258fc9fd41b581a 0 tests/bash/helpers/bats-assert
160000 eb7f42f8d608ac693d7a4b67474f6714ea68cfc5 0 tests/bash/helpers/bats-core
160000 6bee58bec7c2f4aed1a7425ccd4bdc42b4a84599 0 tests/bash/helpers/bats-file
160000 cb5385c2eefd45c4f2121fe4800f27252e3a2ec6 0 tests/bash/helpers/bats-support
```

The expected refusal was reproduced. The disposable worktree was then removed
with `git worktree remove --force`, and `git branch -d repro/f4-submodule`
deleted its branch (Git reported `Deleted branch repro/f4-submodule (was
cfa4d3c).`). Neither cleanup command failed. This forced removal applied
only to the disposable reproduction, not to an IDD issue worktree.

### Manual fallback for an F4 step 5 hold

For an issue worktree whose F4 helper stopped at step 5, run steps (a) to (h)
in order from the primary worktree. F4 step 4 has already completed in this
scenario; verify its resulting primary-branch state and do not repeat it. Do
not proceed past a failure outcome.

Run the entire sequence inside one profile-selected `clone-lock --exec`
invocation. For this repository's `ephemeral-npx` helper profile, the wrapper
starts a shell in the primary worktree and holds the clone-scoped lock until
that shell exits:

```sh
npx --yes --package "<helper-package-spec>" \
  idd-clone-lock --exec --agent-id "<agent-id>" \
  --repo "<primary-worktree-path>" -- \
  bash --noprofile --norc -i
```

Keep that shell open and run every command in (a) to (h) from it. If the lock
cannot be acquired, the wrapped shell does not run; stop. Exit only after (h)
completes or after stopping at a documented failure. If an interactive shell
is unavailable, put the complete (a) to (h) command sequence and its stop
checks in one `bash -se` script passed after `--`; do not run any step outside
the wrapper.

(a) From inside the locked shell, revalidate the claim with the
profile-selected `resume-claim-routing` command and `--assert`. For this
repository's `ephemeral-npx` profile, use:

```sh
if ! VERIFIED_CLAIM_JSON=$(npx --yes --package "<helper-package-spec>" \
  idd-resume-claim-routing --assert --issue "<issue-number>" \
  --claim-id "<claim-id>" --nonce "<nonce>" \
  --worktree "<issue-worktree-path>"); then
  echo "Claim validation failed; stop."
  exit 1
fi
if ! printf '%s' "$VERIFIED_CLAIM_JSON" | jq -e \
  '.state == "already_owned" and .action == "keep" and .reason == "claim-id-match"' \
  >/dev/null; then
  echo "Claim route is not already_owned/keep; stop."
  exit 1
fi
if ! CLAIM_LOCK_JSON=$(npx --yes --package "<helper-package-spec>" \
  idd-claim-lock --check --worktree "<issue-worktree-path>"); then
  echo "Worktree lock check failed; stop."
  exit 1
fi
if ! printf '%s' "$CLAIM_LOCK_JSON" | jq -e \
  --arg agent_id "<agent-id>" --arg claim_id "<claim-id>" \
  '.present == true and .holder.agentId == $agent_id and .holder.claimId == $claim_id' \
  >/dev/null; then
  echo "Worktree lock holder does not match the active claim; stop."
  exit 1
fi
```

This block gates both checks. A successful claim route alone does not prove
lock ownership. If either check fails, do not touch the worktree; stop and
report. Repeat the block immediately before every mutation in (d), (e), and (f),
while the issue worktree still exists.

A successful (f) removes the worktree-local lock with the worktree's
administrative directory; do not expect or try to read that removed lock. Keep
the clone-scoped lock held through (h). Before (h), run the claim route again
from the primary worktree with the same issue, claim ID, nonce, and worktree
path. Its absent-path route must report `state: already_owned`, `action: keep`,
and `reason: claim-id-match`. Also run the profile-selected clone lock check and
require `present: true` with `holder.agentId` equal to this session's agent ID.
The active claim route and the still-held clone-scoped lock together provide
the post-removal evidence; do not check the removed worktree-local lock. If
either check fails, stop before deleting the local branch and report.

(b) Inspect the worktree and submodules without changing them:

```sh
git -C "<issue-worktree-path>" status --porcelain --ignored --untracked-files=normal
git -C "<issue-worktree-path>" submodule status --recursive
git -C "<issue-worktree-path>" submodule foreach --recursive 'git status --porcelain --ignored --untracked-files=normal && git stash list && git rev-list --exclude=refs/tags/\* --glob=refs/\* --count --not --remotes && { git symbolic-ref -q HEAD >/dev/null || git rev-list HEAD --not --remotes --tags --count; }'
```

The probe prints `Entering` lines. Treat status output from the worktree and
each initialized submodule as the preservation inventory for (d). Ordinary
tracked edits, untracked files, and ignored files can proceed to preservation
only when their contents can be safely saved as described in (d). Hold and
change nothing if any command fails or its output is incomplete, if the probe
reports stash entries or nonzero counts, if a submodule has an unexpected
commit or unresolved state, or if any content cannot be preserved. After (d),
repeat these inspections; proceed to (e) only when the worktree status is
empty, the probe prints no status or stash lines, every printed count is `0`,
and the submodule state is understood. Otherwise hold and change nothing.

(c) Read the F4 head-proof comment for this active claim. Verify the comment is
by a trusted marker actor, is unedited, and has no malformed or conflicting
proof for this claim. Require its `claim=` value to match the active claim ID.
Require a reusable proof to match the active claim ID, the PR matched to the
claimed issue, the active branch, and all four SHA values (`f2`, `branch-tip`,
`merge`, and `head`). Apply the pinned v0.18.0 `docs/idd-resume-detail.md`
section **F4 Head Proof** rules for trusted author, claim activation time,
`created_at`/`updated_at`, duplicates, malformed fields, and conflicts. Parse
its `branch=` and `branch-tip=` fields into `PROOF_BRANCH` and
`PROOF_BRANCH_TIP`, respectively. Set `PR_NUMBER`, `PROOF_MERGE_SHA`, and
`PROOF_HEAD_SHA` from that validated proof; do not treat those proof values as
a live PR read. Treat `PROOF_BRANCH_TIP` only as the expected local SHA. Take
the branch name from the JSON
returned by the successful `resume-claim-routing --assert` in (a), and require
it to match the proof's `branch=` value. Never paste a proof-derived branch
name into shell source. Extract and validate the branch as data, then quote
every argument that uses it:

```sh
BRANCH_NAME=$(printf '%s' "$VERIFIED_CLAIM_JSON" | jq -er '.active_claim.branch')
if ! git check-ref-format "refs/heads/$BRANCH_NAME"; then
  # Hold and stop.
  exit 1
fi
if ! LOCAL_BRANCH_TIP=$(git rev-parse --verify "refs/heads/$BRANCH_NAME"); then
  echo "Branch-tip verification failed; hold and stop."
  exit 1
fi
if [ "$BRANCH_NAME" != "$PROOF_BRANCH" ] ||
   [ "$LOCAL_BRANCH_TIP" != "$PROOF_BRANCH_TIP" ]; then
  printf 'Branch values: actual=%s expected=%s\n' \
    "$BRANCH_NAME" "$PROOF_BRANCH"
  printf 'Branch-tip values: actual=%s expected=%s\n' \
    "$LOCAL_BRANCH_TIP" "$PROOF_BRANCH_TIP"
  echo "Hold and stop."
  exit 1
fi
```

Compare `LOCAL_BRANCH_TIP` with the proof's `branch-tip=` SHA. On mismatch or
failure, hold, report both values, and change nothing. Repeat the claim, lock,
and branch-tip checks immediately before (f), using
the latest successful claim JSON. Repeat the branch-tip comparison again in
(h) before deleting the local branch.

(d) Preserve the items reported by (b) outside the repository by hand. For the
superproject and each affected initialized submodule, save staged index changes
and unstaged worktree changes in separate patch files outside the repository.
The superproject patches do not contain submodule file edits. Create both
patches successfully and verify reverse applicability before restoring any
tracked path:

Set `OUTSIDE_DIR` to a verified absolute directory outside every affected
repository. Initialize the repository list once and create a new, unique
directory for this preservation run before iterating:

```sh
REPO_PATHS=()
PATCH_ROOT=$(mktemp -d "$OUTSIDE_DIR/idd-f4-preserve.XXXXXX") || {
  echo "Could not create a new preservation directory; stop before changing tracked paths."
  exit 1
}
```

For the superproject and every affected initialized submodule, set `REPO_PATH`
to its absolute path, append it to `REPO_PATHS`, and set `LABEL` to a unique,
filename-safe identifier (for example, `superproject` or `submodule-1`).
Complete patch creation and both reverse checks for every affected repository
before restoring any tracked path:

```sh
INDEX_PATCH="$PATCH_ROOT/$LABEL-index.patch"
WORKTREE_PATCH="$PATCH_ROOT/$LABEL-worktree.patch"
REPO_PATHS+=("$REPO_PATH")
if [ -e "$INDEX_PATCH" ] || [ -L "$INDEX_PATCH" ] ||
   [ -e "$WORKTREE_PATCH" ] || [ -L "$WORKTREE_PATCH" ]; then
  echo "A preservation patch destination already exists; stop without overwriting it."
  exit 1
fi
if ! git -C "$REPO_PATH" diff --cached --binary -- . > "$INDEX_PATCH"; then
  echo "Index patch creation failed; stop without restoring tracked paths."
  exit 1
fi
if ! git -C "$REPO_PATH" diff --binary -- . > "$WORKTREE_PATCH"; then
  echo "Worktree patch creation failed; stop without restoring tracked paths."
  exit 1
fi
if ! git -C "$REPO_PATH" apply --allow-empty --cached --check --reverse "$INDEX_PATCH"; then
  echo "Index patch verification failed; stop without restoring tracked paths."
  exit 1
fi
if ! git -C "$REPO_PATH" apply --allow-empty --check --reverse "$WORKTREE_PATCH"; then
  echo "Worktree patch verification failed; stop without restoring tracked paths."
  exit 1
fi
```

If either patch command fails, either patch file is missing, or either reverse
check fails for any affected repository, stop and do not restore tracked paths
in any repository. Only after every repository's two patches pass, move
untracked and ignored files, including non-reproducible submodule leftovers, to
a verified location outside the repository; move rather than copy them. Do
this before restoring tracked paths, because a tracked path recreated with
untracked contents could otherwise be overwritten by the restore. Do not
commit them, and never commit or push secrets such as `.env`. Verify every
saved or moved item before continuing. If preservation, moving, or verification
fails, stop, report what was preserved, leave it outside the worktree, and do
not run (e).

Only after every repository's two patches pass and every untracked or ignored
item has been moved and verified, restore tracked paths in each recorded
repository:

```sh
for REPO_PATH in "${REPO_PATHS[@]}"; do
  if ! git -C "$REPO_PATH" restore --source=HEAD --staged --worktree -- .; then
    echo "Tracked-path restore failed; stop and keep the external preservation files."
    exit 1
  fi
done
```

If tracked-path restore fails, stop, report what was preserved, keep the
external preservation files, and do not run (e).

(e) With the worktree still registered, and after the repeated clean-state
checks in (b), deinitialize its submodules:

```sh
git -C "<issue-worktree-path>" submodule deinit --all
```

On failure, stop and report it. Any content moved in (d) stays moved.

(f) Try non-forced removal:

```sh
git worktree remove "<issue-worktree-path>"
```

On success, continue to (h). If Git reports `fatal: working trees containing
submodules cannot be moved or removed`, the worktree may be partly changed:
inspect it and stop. On any other failure, stop and report it.

(g) Forced removal is not part of this fallback, for any claim state. The F4
session never runs `git worktree remove --force`, and neither does an operator
on this route. Upstream kurone-kito/idd-skill#5426 found that a forced removal
deletes the worktree-local claim lock and the generated-tokens record, which the
F4 run needs. Its §LWR removal route applies to stale or released claims only.
Upstream recorded option 2 on 2026-12-01 (kurone-kito/idd-skill#5426). Its
implementation (kurone-kito/idd-skill#5434, via pull request #5436) is in tag
`v0.19.0`, and this repository's pin v0.18.0 does not contain it. For a worktree
with a populated submodule, the hold stands. Make no manual move and no forced
removal. Report the hold instead.

(h) After (f) removes the worktree, refresh
`VERIFIED_CLAIM_JSON` with the post-removal claim route from (a), using the same
issue, claim ID, nonce, and worktree path. Require its absent-path route to
report `state: already_owned`, `action: keep`, and `reason: claim-id-match`.
Then run the profile-selected clone-lock check from the locked shell:

```sh
if ! VERIFIED_CLAIM_JSON=$(npx --yes --package "<helper-package-spec>" \
  idd-resume-claim-routing --assert --issue "<issue-number>" \
  --claim-id "<claim-id>" --nonce "<nonce>" \
  --worktree "<issue-worktree-path>"); then
  echo "Post-removal claim validation failed; stop."
  exit 1
fi
if ! printf '%s' "$VERIFIED_CLAIM_JSON" | jq -e \
  '.state == "already_owned" and .action == "keep" and .reason == "claim-id-match"' \
  >/dev/null; then
  echo "Post-removal claim route is not already_owned/keep; stop."
  exit 1
fi
if ! CLONE_LOCK_JSON=$(npx --yes --package "<helper-package-spec>" \
  idd-clone-lock --check --repo "<primary-worktree-path>"); then
  echo "Clone lock check failed; stop."
  exit 1
fi
if ! printf '%s' "$CLONE_LOCK_JSON" | jq -e \
  --arg agent_id "<agent-id>" \
  '.present == true and .holder.agentId == $agent_id' >/dev/null; then
  echo "Clone lock is not held by this session; stop."
  exit 1
fi
BRANCH_NAME=$(printf '%s' "$VERIFIED_CLAIM_JSON" | jq -er '.active_claim.branch')
if ! git check-ref-format "refs/heads/$BRANCH_NAME"; then
  echo "Verified claim branch is not a valid ref; stop."
  exit 1
fi
if ! LOCAL_BRANCH_TIP=$(git rev-parse --verify "refs/heads/$BRANCH_NAME"); then
  echo "Post-removal branch-tip verification failed; stop before deleting the local branch."
  exit 1
fi
if [ "$BRANCH_NAME" != "$PROOF_BRANCH" ] ||
   [ "$LOCAL_BRANCH_TIP" != "$PROOF_BRANCH_TIP" ]; then
  printf 'Post-removal branch values: actual=%s expected=%s\n' \
    "$BRANCH_NAME" "$PROOF_BRANCH"
  printf 'Post-removal branch-tip values: actual=%s expected=%s\n' \
    "$LOCAL_BRANCH_TIP" "$PROOF_BRANCH_TIP"
  echo "Stop before deleting the local branch."
  exit 1
fi
```

Require the proof's `branch=` to match `BRANCH_NAME` and `LOCAL_BRANCH_TIP` to
match its `branch-tip=` SHA. Do not look for the removed worktree-local lock.
If either post-removal check fails, stop before deleting the local branch and
report. Confirm the primary worktree remains at the development branch state
left by F4 step 4 (for this default-branch case, `origin/master`). The branch
tip check above is immediately before deleting the branch name from the
verified active-claim JSON:

```sh
git branch -d -- "$BRANCH_NAME"
```

This succeeds when the branch is merged into `HEAD`. On failure, stop and
report it. Never use `-D`.

Record F4 steps 4 to 6 as completed by the helper, completed by hand, or
skipped, with evidence. Step 4 was already completed by the helper before its
step 5 hold; verify that state and do not repeat its switch or fast-forward.
Step (f), followed by (h), completes the worktree and local-branch parts of
step 5; do not repeat that removal. For step 6, after
cleanup, re-read the matched PR and its merge commit through GitHub's REST API.
Require the live PR number, branch, closed/merged state, merge commit SHA, and
derived merged head SHA to match the reusable proof's `pr`, `branch`, `merge`,
and `head` fields. Apply the pinned v0.18.0 **F4 Head Proof** post-cleanup
validation: stop on any failed or inconclusive read, invalid SHA, wrong PR
state, commit-object shape failure, or mismatch. For a two-parent merge, derive
`PR_HEAD_SHA_F3` from parent 2 and require it to equal the live PR head; for a
one-parent merge, use the live PR head. In both cases require the derived head
and merge SHA to equal the proof's `head` and `merge` values. Then read
GitHub's `delete_branch_on_merge` setting. When it is true, record that remote
branch deletion was skipped. When false, use the profile-selected
`delete-remote-branch` helper with the verified `PR_HEAD_SHA_F3`; its
expected-SHA lease must compare against that merged PR head. If it did not
complete, an authorized operator may finish it with that helper. Stop and
report on an unreadable setting, helper refusal, SHA mismatch, or inconclusive
deletion. For the git-only reproduction above, no F4 helper steps were run.

### Unresolved project options

The maintainer chose on 2026-11-14, in issue #733.

1. Chosen: escalate the observed mismatch upstream to
   `kurone-kito/idd-skill`. The handoff is the 2026-11-14 finding in gist
   `9f2d7871542cb2f7a255f92a7c1232d0`, file `idd-skill-upstream-findings.md`.
2. Not chosen: change the worktree layout so IDD worktrees do not hold
   populated submodules.

This record does not implement the upstream change and does not change the
worktree layout. Criterion 7 in `docs/idd-user-global-reimport.md` stays
`partially verified`. A forced removal is not helper completion.

On 2026-12-01 upstream kurone-kito/idd-skill#5426 recorded option 2: the F4
helper moves the worktree-private `modules` directory itself in step 5, after
the operator runs `git submodule deinit --all`. The decision is recorded, and
kurone-kito/idd-skill#5426 closed on 2026-12-02. The implementation is
kurone-kito/idd-skill pull request #5436, which closes issue #5434 and was
merged as `248246666` on 2026-12-02. It is in tag `v0.19.0`. Populated-submodule
holds stay held until this repository's pin moves to a tag that contains it. The
pin move is decided in `docs/idd-v018-leftover-decisions.md` and tracked by
roadmap #768.

The step (g) permission is withdrawn. The F4 session never runs
`git worktree remove --force`, and no manual move or forced removal is part of
the F4 fallback for a populated submodule.

### Operator-removed F4 worktree route

**One-off approved route, 2026-12-06 (an exception, not a procedure).** On the
F4 for issue #771 (PR #774), the helper held at `submodule-worktree`. After the
operator ran `git submodule deinit --all` (without `-f`) and the helper was
rerun, `git worktree remove` still refused with 'the modules directory of the
worktree git directory remains'. The repository owner explicitly approved each
of the two manual steps in chat: the deinitialization, and the deletion of
`.git/worktrees/<name>/modules`, after the primary `.git/modules` was checked to
hold the same pinned commits. This was one approved exception for that hold. It
is not a template, and the approval does not carry forward to any later hold.
The rule for F4 sessions is unchanged: make no manual move, and report the hold.

This route applies when an operator removed the issue worktree and its local
branch before F4 step 5 ran, so the helper stops at `proof-worktree-missing`.
The payload row for that hold says the session continues from step 7 only
after the operator confirms. The checks below define that confirmation.

This route is the one place that accepts a missing local branch. The
`branch-absent` row says that no trusted proof can stand without the local
branch. That rule still applies on every other path; this route does not
override it there. The route runs no `git worktree remove`, no
`git worktree prune`, and never `git worktree remove --force`. It does not
recreate the removed worktree or the local branch.

Before the checks, run the post-removal claim revalidation from step (h) of the
manual fallback above, with the same issue, claim ID, nonce, and worktree path.
The absent-path route must report `state: already_owned`, `action: keep`, and
`reason: claim-id-match`. The clone-scoped lock must be held by this session.
Any failure stops the route before step 7.

Run these four checks before step 7. A failed or inconclusive check is a hold:
report it and change nothing.

1. **Local state.** `git worktree list --porcelain` has no entry for the
   claimed worktree path. `git branch --list` finds no local branch with the
   exact claimed branch name. The primary checkout is on the development branch
   and matches its `origin` counterpart, which shows that F4 step 4 completed.
   A primary checkout that is behind or dirty is a hold.
2. **Remote state.** Read the status line of
   `gh api -i repos/<owner>/<repo>/branches/<branch>`, where `<branch>` is
   URL-encoded (`/` becomes `%2F`), so that the path names the claimed branch
   exactly. Only HTTP 404 passes.
   Any other status, including an authentication or rate-limit error, is a
   hold. Read `delete_branch_on_merge` with
   `gh api repos/<owner>/<repo> --jq .delete_branch_on_merge`. A `true` value
   means remote deletion is skipped, so step 6 is recorded as skipped. A
   `false` value means the operator must delete the remote branch by hand with
   the expected SHA, as the `proof-worktree-missing` row says. Until that
   happens, the route is a hold. After it happens, reread the 404, and check 4
   must state that step 6 was completed by hand.
3. **Proof.** At least one trusted `idd-f4-head-proof` comment for this claim
   must exist, and all of them must agree. They must follow the F4 Head Proof
   rules in `docs/idd-resume-detail.md`. A missing, conflicting, malformed, or
   edited proof is a hold. The proof's `pr` and `claim` must match this issue's
   PR and active claim. Read the live PR through the REST API. It must be
   `closed`, with
   `merged` set to `true`. `head.ref` must equal the proof's `branch`,
   `merge_commit_sha` must equal `merge`, and the merged head must equal
   `head`. Read the merge commit with
   `gh api repos/<owner>/<repo>/git/commits/<merge_commit_sha>`. For a
   two-parent merge, the merged head is parent 2. For a one-parent merge, it is
   the PR's `head.sha`. Any other parent count is a hold. The merged head must
   equal both the live `head.sha` of the PR and the proof's `head`. The proof's
   `f2` and `branch-tip` values are recorded only. This route cannot compare them,
   because the local branch no longer exists.
4. **Operator confirmation.** A comment on the issue that is not an IDD marker.
   It is posted after the F4 hold comment (the comment that reports the held
   step), by a trusted actor under the trusted marker actor policy. It names
   the removed worktree path and branch. Those values must exactly match the
   active claim's worktree path and branch. The comment also states that step 5
   was completed by hand and that step 6 was either skipped or completed by
   hand. The session never writes this comment. If it is absent or does not
   match, the route is a hold.

Step 7 starts only after check 4 passes.

This route runs no mutating or removal worktree command (`git worktree add`,
`remove`, or `prune`). The read-only `git worktree list` in check 1 is allowed.
If `git worktree list` still shows the claimed worktree, the route does not
apply: stop, report it, and follow the `proof-worktree-missing` row.
