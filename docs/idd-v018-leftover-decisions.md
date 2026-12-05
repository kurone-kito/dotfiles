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
   the receipt "for that machine only". The wording is from commit `54fb14847`
   on `main` (tip `7826dde05`), and the decision commit is `7c4dcf1d`. Both are
   dated 2026-12-04, so they postdate the pin. Its decision, from idd-skill
   #5469 (closed, option 1), is that the installer owns the receipt on each
   machine, chezmoi deploys it there, and each re-import regenerates it.
   The section says that the receipt's current-link and OpenCode entries are
   under the data root, and that the skill-dispatch and harness entries are
   absolute paths under the user's home directory. It says that a receipt must
   not be copied between homes.

   This is a deviation from upstream: the recommended option, which the user
   approved, gave two reasons for not committing the receipt. This repository
   is public, and the receipt holds absolute paths under the user's home
   directory.

2. **v0.19.0 is not adopted now.** This follows the plan of idd-skill roadmap
   #5494, which plans a separate dotfiles issue for the pin move once the
   v0.20.0 tag (idd-skill #5500) exists. Two facts are recorded for that plan.
   The `v0.19.0` tag contains the F4 modules move (idd-skill commit
   `248246666`, the merge of PR #5436 for issue #5434). It does not contain
   the `instructionsSource` opt-in, which #5494 names as PR #5482 (merge
   `38dd8972a`).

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
