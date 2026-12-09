---
type: reference
title: IDD Advisory Gate Runbook
description: Explains how to read a startup_failure of the idd-advisory-convergence gate, which checks to record, and what not to change while the gate is down.
tags: [idd, ci, runbook]
---

# IDD Advisory Gate Runbook

## Timeline (UTC)

The 13 `startup_failure` runs, by start time:

- 2026-12-03T03:36:13Z, run 47028910157
- 2026-12-03T09:35:15Z, run 47077500116
- 2026-12-03T10:03:40Z, run 47082251722
- 2026-12-03T10:32:12Z, run 47087018481
- 2026-12-03T11:03:51Z, run 47092229740
- 2026-12-03T11:40:18Z, run 47098161037
- 2026-12-03T12:24:00Z, run 47105218292
- 2026-12-03T12:46:11Z, run 47108871485
- 2026-12-03T13:14:39Z, run 47113658837
- 2026-12-04T12:37:04Z, run 47335898089
- 2026-12-05T11:26:27Z, run 47514478673
- 2026-12-05T11:48:36Z, run 47516349563
- 2026-12-05T12:51:50Z, run 47521902763

Boundary successes: 2026-12-02T14:54:27Z, run 46908106263 (last before the
window), and 2026-12-05T12:59:39Z, run 47522551058 (first after it).

Later runs on 2026-12-06 (created times; none is `startup_failure`):

- 2026-12-06T06:42:24Z, run 47619244094, `success`
- 2026-12-06T09:28:24Z, run 47633289669, `failure`, on branch
  `issue/771-fix-nvim-use-clip-exe-powershell-exe-wsl`
- 2026-12-06T09:43:19Z, run 47634615701, `failure`, on the same branch
- 2026-12-06T10:00:18Z, run 47636073973, `success`

The two `failure` runs are job failures, which are a different condition from
`startup_failure`.

## Read-only checks

Recorded in UTC on 2026-12-06 (15:28Z). These commands read state only. Use them
as written.

```sh
gh repo view kurone-kito/dotfiles --json visibility -q .visibility
gh api repos/kurone-kito/dotfiles/actions/permissions -q '"enabled=\(.enabled) allowed_actions=\(.allowed_actions)"'
gh api repos/kurone-kito/dotfiles/actions/permissions/workflow -q '"default_workflow_permissions=\(.default_workflow_permissions) can_approve_pull_request_reviews=\(.can_approve_pull_request_reviews)"'
gh api --paginate "repos/kurone-kito/dotfiles/actions/workflows/dotfiles-idd-advisory-convergence.yml/runs?per_page=100" -q '.workflow_runs[] | select(.created_at >= "2026-12-02T00:00:00Z") | select(.conclusion == "startup_failure" or .conclusion == "success" or .conclusion == "failure") | "\(.id) \(.conclusion) \(.created_at)"' | sort -k3
gh api --paginate "repos/kurone-kito/dotfiles/actions/workflows/dotfiles-idd-advisory-convergence.yml/runs?per_page=100" -q '.workflow_runs[].created_at' | sort | head -1
```

The last command is a coverage check. It must print a time before
`2026-12-02T00:00:00Z`. If it does not, the listing does not reach back to the
window start, and the run-list command is not complete. The form `gh run list
--created ">=2026-12-02"` and the API `created=` filter both omitted run
47108871485 when checked on 2026-12-07. The workflow has 100 runs in total, and
its earliest run is dated 2026-10-29T11:47:05Z (the coverage check). The command
above pages through that listing and filters `created_at` in jq instead.

Values read on 2026-12-06:

- Visibility: `PUBLIC`.
- `enabled=true allowed_actions=all`.
- `default_workflow_permissions=read can_approve_pull_request_reviews=false`.
- The run-list command prints 21 lines: 13 `startup_failure`, 6 `success`, and 2
  `failure`. The coverage check prints `2026-10-29T11:47:05Z`.

These values describe the state at the time of the read. They do not show the
state before 2026-12-05.

## Prerequisites and reading a startup_failure

- Record each value from the read-only checks with the read time: the repository
  visibility, `enabled`, `allowed_actions`, `default_workflow_permissions`, and
  `can_approve_pull_request_reviews`. This runbook does not establish whether
  any of them affects the gate.
- A `startup_failure` run has no jobs and no check run. It did not start. Do not
  read it as a failed check.
- A job failure (`conclusion` `failure`) is different: it has a check run and
  failed jobs.
- Confirm which commit a run used before reading its result for a PR head: `gh
  run list --workflow dotfiles-idd-advisory-convergence.yml --limit 500 --json
  databaseId,headSha`. The `--limit` is needed because the default is 20.

## Owner report (unconfirmed)

The maintainer reports that a repository Actions setting was changed on
2026-12-05, after which the gate passed. The setting and the exact time of the
change are not recorded here. The root cause is unconfirmed.

## What not to do

- Do not remove the required check `idd-advisory-convergence` from the ruleset
  named `main` (id 18861545, which targets the default branch `master`) to let a
  PR merge. Ruleset changes are out of scope for this runbook.
- Do not use the external-check waiver for a `startup_failure`. There is no
  check run to waive.
- Do not treat a manual `workflow_dispatch` run (input `pr_number`, workflow
  lines 131 to 137) as the recovery. Whether such a run can supply the required
  check is not established here.
- Do not push a new commit, or merge the base branch in, to force a new run. The
  recovery in step 3 below uses no new commit. The branch-sync merge named in
  the stale-definition rule (pinned upstream lines 295 to 304) needs that rule's
  precondition, which does not hold here (see step 3).

## If startup_failure recurs

1. Run the read-only checks and record the values with the UTC time of the read.
2. Record the run ID, its start time, its head SHA, and the text shown on the
   run page.
3. Close and reopen the PR on the same head, with no new commit. The pinned
   upstream IDD instructions
   ([`idd-template/.github/instructions/idd-ci.instructions.md`](https://github.com/kurone-kito/idd-skill/blob/b2752028e7ca3c1397138b58556cfc5883364164/idd-template/.github/instructions/idd-ci.instructions.md),
   lines 295 to 310) state two rules. The first, "Stale workflow definition
   after a rerun", says: "If a required check keeps failing the same way after a
   rerun and its workflow file changed on `{development-branch}` since, the
   recovery is a new event: a branch-sync merge (...) or reopening the PR." Its
   precondition does not hold here: the workflow file has no change after
   `6ec57cf` (2026-11-28T00:31:42+09:00), which precedes the window. The second
   says that a `startup_failure` of `idd-advisory-convergence` is recovered by
   closing and reopening the PR on the same head, with no new commit. The pinned
   upstream text attributes that second rule to kurone-kito/idd-skill PR #5153,
   observed on 2026-11-09; this runbook does not verify that attribution. The
   reopen is not a verified fix. On 2026-12-05 the first reopen on head
   `c8e9833` (12:51:48Z) ended `startup_failure` again (run 47521902763). The
   reopen at 12:59:37Z succeeded after the maintainer reports a repository
   Actions setting was changed. If the new run does not succeed, hold. Do not
   loop reruns.
4. If the hold continues, open a new issue with the records. Do not edit the
   ruleset, and do not merge around the gate. The owner decides the next step.

The pinned upstream tree is v0.18.0 (commit b2752028), not a vendored copy.
The overlay's older reference to `0.17.0/` is historical.
