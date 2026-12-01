---
description: Close a merged slice — confirm merge and CI live, set the plan to Merged, log and message the close, archive messages, and (parent) remove the slice's worktrees, per ~/.claude/knowledge/slice-process.md
argument-hint: "<slice-id> [<pr-number>...]"
allowed-tools: Bash(gh:*), Bash(git:*), Bash(slice-msg:*), Bash(date:*), Bash(cp:*), Bash(mkdir:*), Read, Edit, Glob, Grep, SendMessage, AskUserQuestion
---

Close slice `$ARGUMENTS`. You may be the parent or the child; the steps say which ones only the parent does. Follow the track's `CLAUDE.md` and its Track settings.

1. **Find the PRs.** Use the numbers given. Otherwise read the PR links from the plan copy's Status and Phase log. One slice may have one PR per repo.
2. **Confirm each one live; never from memory or the plan:**
   ```
   gh pr view <n> --repo <owner/repo> --json state,isDraft,mergedAt,mergeCommit,headRefName,headRefOid,url
   ```
   - If a PR isn't `MERGED`, **stop** and report its actual state. Don't call it merged, ready or draft based on anything other than this output.
   - For the merge commit, check the default branch's run on that sha: `gh run list --repo <owner/repo> --commit <sha>`, or the track's pipeline check. Report the raw counts the track's rules ask for, not a check's colour.
   - If the run is red or still going, stop and report it.
3. **Update the plan:**
   - The slice copy: set Status to `Merged — PR #<n> <merge sha>, <UTC date>; merge run <id> <counts>`. A child does this.
   - The master copy: sync it from the slice copy. Only the parent does this.
4. **Log the close:**
   ```
   slice-msg $SLICE <from> <to> "<note>" "Slice <id> closed: PR #<n> merged <sha>, run <id> <counts>."
   ```
   - The child writes `child-initiated` as the note.
   - The parent writes `approver: approved as drafted` only after showing the approver the text.
5. **Message the parent (child only).** Read `PARENT:` from this folder's `CLAUDE.md`, then `SendMessage` the logged line. If the send fails, append `· SEND FAILED: <error>` with `slice-msg` and tell the approver.

   A child stops here. It can't remove the worktree it's running in.
6. **Archive (parent only).** Handle `MESSAGES.md` and the review rounds file as the setting `message log at close` says. Add any cross-slice lesson to the track's lessons log.
7. **Remove the worktrees (parent only).** Do this only for worktrees `/start-slice` created, as recorded in the plan copy's Prep. For each one, `WT=<SLICE>/<repo>` and `SRC=$ROOT/<repo>`:
   1. **Check that nothing would be lost.** Every check must pass before you remove anything:
      - `git -C $WT status --porcelain` is empty, so nothing is uncommitted. Ignore build output that `.gitignore` covers.
      - `git -C $WT rev-parse HEAD` equals the PR's `headRefOid`. That means the merged PR holds every commit in the worktree.
      - The child session for this slice has ended. Ask the approver if you aren't sure.

      If any check fails, stop and report it with the output. Don't force anything.
   2. **Remove the worktree:** `git -C $SRC worktree remove $WT`, without `--force`, then `git -C $SRC worktree prune`.
   3. **The local branch:** list it, and delete it only with the approver's go. Use `git -C $SRC branch -d <branch>`. If git refuses because of a squash merge, `-D` is allowed only once the `headRefOid` check above has passed. Never delete the remote branch here.
   4. **Refresh your clone:** `git -C $SRC fetch origin --prune`, so `origin/<default>` includes the merge before the next slice branches from it.

   Leave the slice folder itself (its `CLAUDE.md`, plan copy and `MESSAGES.md`) in place, as the record.
8. **Reply** with each PR's state, merge sha and run counts, the files you updated, and the worktrees removed or kept, with the reason for any kept.
