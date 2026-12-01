---
description: Hand the parent role to a fresh session — update the handoff file, name the next parent, and list the PARENT updates for running children, per ~/.claude/knowledge/slice-process.md
argument-hint: "[<next-parent-name>]"
allowed-tools: Read, Write, Edit, Glob, Grep, Bash, ListAgents, AskUserQuestion
---

You are the **parent**, handing off to a fresh session. Follow `~/.claude/knowledge/slice-process.md` "Fresh parent and handoff" together with this track's `CLAUDE.md`.

1. **Name the next parent.** Use `$ARGUMENTS` if given. Otherwise take the `parent session name` pattern from Track settings and add one to your own number.
2. **Check live state; don't rely on memory.**
   - For each open PR: `gh pr view <n> --json state,isDraft,mergedAt,headRefOid,statusCheckRollup`.
   - For each running child: the last entries in its `MESSAGES.md`, and its plan copy's Status.
3. **Update the handoff file** (`HANDOFF.md` in `$ROOT`, unless the track names another). Keep it short and current:
   - **Now:** one line per slice: id, phase, PR and head sha, open STOP, and who is waiting on whom.
   - **Next:** what the next parent does first, in order.
   - **Open questions for the approver,** each with your recommendation.
   - **Plans in review:** path, round, and findings still open.
   - **Recent decisions:** date, the approver's exact words where they exist (otherwise marked "parent's summary"), and where each is recorded.
   - **Don't repeat what's already in the rules or the plans.** Link to them instead.
   - Strike out or remove items that are done. Don't let the file grow by appending.
4. **Prepare the `PARENT:` updates.** For each running child, give the slice folder and the new `PARENT: <next-parent-name>` line. Edit the line yourself only if the track lets the parent write a child's `CLAUDE.md`; otherwise list the edits for the approver.
5. **Reply with:**
   - the handoff path;
   - the next parent's name;
   - the start prompt for it (`Read $ROOT/HANDOFF.md and $ROOT/CLAUDE.md, then message each running child your name. Don't replay the old session.`);
   - the `PARENT:` edits.

   Then stop. Don't start new work in this session after a handoff.
