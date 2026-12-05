---
type: guide
title: v0.18.0 leftover decisions and the receipt deviation
description: Records the 2026-12-04 decisions on the idd-skill v0.18.0 leftovers (receipt.json not committed, v0.19.0 not adopted now, #738 and #740 open, #768 closed with the pin-move issue) and the approved deviation from upstream's receipt step.
---

# v0.18.0 leftover decisions and the receipt deviation

The repository pin is idd-skill v0.18.0 (`b2752028`). On 2026-12-04 the
user decided four things about the v0.18.0 leftovers. Each decision follows
the recommended option that the user approved.

## Decisions

1. **`receipt.json` is not committed to this repository.** Step 3 of the
   "Receipt ownership on chezmoi-managed homes" section of idd-skill
   `docs/user-global-install.md` on `main` (line 171) asks that chezmoi manage
   the receipt "for that machine only". The wording is from commit [`54fb1484`][commit-54fb1484]
   on `main` (tip [`7826dde0`][commit-7826dde0]), and the decision commit is
   [`7c4dcf1d`][commit-7c4dcf1d]. Both are dated 2026-12-04, so they postdate
   the pin. Its decision, from idd-skill [#5469][issue-5469] (closed, option
   1), is that the installer owns the receipt on each machine, chezmoi deploys
   it there, and each re-import regenerates it.
   The section says that the receipt's current-link and OpenCode entries are
   under the data root, and that the skill-dispatch and harness entries are
   absolute paths under the user's home directory. It says that a receipt must
   not be copied between homes.

   This is a deviation from upstream: the recommended option, which the user
   approved, gave two reasons for not committing the receipt. This repository
   is public, and the receipt holds absolute paths under the user's home
   directory.

2. **v0.19.0 is not adopted now.** This follows the plan of idd-skill roadmap
   [#5494][issue-5494], which plans a separate dotfiles issue for the pin move
   once the v0.20.0 tag (idd-skill [#5500][issue-5500]) exists. Two facts are
   recorded for that plan. The `v0.19.0` tag contains the F4 modules move
   (idd-skill commit [`248246666`][commit-248246666], the merge of PR
   [#5436][pull-5436] for issue [#5434][issue-5434]). It does not contain the
   `instructionsSource` opt-in, which #5494 names as PR [#5482][pull-5482]
   (merge [`38dd8972`][commit-38dd8972]).

3. **#738 and #740 stay open** until #740's Ready signal holds.

4. **#768 is closed** when the pin-move issue is created.

## Open questions for the pin-move issue

These are questions, not decisions. The pin-move issue answers them.

- Whether chezmoi can manage a machine-local receipt without committing it.
- The conflict between the upstream installer step, which runs on each machine,
  and the reimport procedure's statement in `docs/idd-user-global-reimport.md`
  about running the installer against the live home. That document is not
  edited here, because #740's Out of scope list forbids editing it before its
  verified condition holds. Its statements about `receipt.json` are a follow-up
  for the pin-move issue.

[commit-54fb1484]: https://github.com/kurone-kito/idd-skill/commit/54fb1484718155d7fdad56985f40c368007bbfe3
[commit-7826dde0]: https://github.com/kurone-kito/idd-skill/commit/7826dde05f4f8518743e44686e4a59bc51bd52f4
[commit-7c4dcf1d]: https://github.com/kurone-kito/idd-skill/commit/7c4dcf1d4b1440add2f2b6ece6e1562cc0d93f71
[commit-248246666]: https://github.com/kurone-kito/idd-skill/commit/248246666abf75dd413603c28a785fdd44ab3792
[commit-38dd8972]: https://github.com/kurone-kito/idd-skill/commit/38dd8972a5d876de8d3d428c2f3c442b79ce10a0
[issue-5434]: https://github.com/kurone-kito/idd-skill/issues/5434
[issue-5469]: https://github.com/kurone-kito/idd-skill/issues/5469
[issue-5494]: https://github.com/kurone-kito/idd-skill/issues/5494
[issue-5500]: https://github.com/kurone-kito/idd-skill/issues/5500
[pull-5436]: https://github.com/kurone-kito/idd-skill/pull/5436
[pull-5482]: https://github.com/kurone-kito/idd-skill/pull/5482
