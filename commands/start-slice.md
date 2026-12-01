---
description: Release an approved slice plan to a child — create the sibling slice folder, one git worktree per repo from the parent's clones, the plan copy, the child CLAUDE.md with PARENT, and print the start line, per ~/.claude/knowledge/slice-process.md
argument-hint: "<slice-id or ticket-key> [--folder <path>]"
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(git:*), Bash(mkdir:*), Bash(cp:*), Bash(ls:*), Bash(shasum:*), Bash(gh:*), Bash(slice-msg:*), AskUserQuestion
---

You are the **parent**, releasing slice `$ARGUMENTS` to a child. Follow `~/.claude/knowledge/slice-process.md` together with the track's `CLAUDE.md`. If the story path recorded settings in the plan's header, use those.

`$ROOT` is this session's folder, and it holds the repos you cloned. The child gets its own folder **beside** `$ROOT`, never inside it. A `CLAUDE.md` inside `$ROOT` would load into this session whenever it reads the child's files.

## 1. Check the plan is released
- Its Status must read `Reviewed — cleared R<n>` and record the approver's approval.
- Every finding must be closed.
- The plan must name, for each repo, the branch (`feature/<slice-branch>`) and the default branch it comes from.

If any of these is missing, stop and say what.

## 2. Choose the slice folder
- Use `--folder` if given.
- Otherwise use the `slice folder` setting. The default is `$ROOT-<suffix>`, a sibling of `$ROOT`:
  - for a story that is one slice: `<ROOT>-child` (`<KEY>/` → `<KEY>-child/`);
  - for one slice of a split story or feature: `<ROOT>-<slice id, lower case>`.
- The folder must not exist yet, or must be empty. Never reuse a folder that holds another slice's work. Never put it inside `$ROOT`.

## 3. Make one worktree per repo
Do this only for the repos the plan changes. With `slice working copy: fresh clone`, skip this step; the child clones in Prep. For each repo, `SRC=$ROOT/<repo>`:

1. **Check the source:**
   - `git -C $SRC rev-parse --is-inside-work-tree` must succeed.
   - Note `git -C $SRC status --porcelain`. Uncommitted changes in your clone don't block a worktree, but report them.
2. **Fetch:** `git -C $SRC fetch origin --prune`.
3. **Find the default branch:** `git -C $SRC symbolic-ref --short refs/remotes/origin/HEAD`, for example `origin/master`. If that fails, use the branch the plan names and say so.
4. **Check the branch is new:**
   - `git -C $SRC rev-parse --verify --quiet refs/heads/<branch>` must find nothing locally.
   - `git -C $SRC ls-remote --heads origin <branch>` must find nothing on the remote.

   If it already exists in either place, stop and ask. Don't reuse it, rename it or delete it.
5. **Create the worktree:**
   ```
   git -C $SRC worktree add --no-track -b <branch> <SLICE>/<repo> <origin/default>
   ```
6. **Check it:**
   - `git -C <SLICE>/<repo> status -sb` shows `<branch>` with no upstream.
   - `git -C <SLICE>/<repo> rev-parse HEAD` equals `git -C $SRC rev-parse <origin/default>`.

   Record the sha.

If any repo fails, stop. Report which worktrees were created and leave them, so the approver can decide. Don't remove anything yourself.

## 4. Copy the plan
Copy the plan into the slice folder as its working copy. In its Prep section, record:
- the master copy's sha256;
- for each repo: the worktree path, its source clone, the branch, and the base sha;
- "Prep step 1 done by /start-slice".

## 5. Write the child `CLAUDE.md`
Write `<SLICE>/CLAUDE.md` from `~/.claude/knowledge/child-CLAUDE.md.template`:
- the slice id, the plan copy's path, and the track `CLAUDE.md` path (or "settings in the plan header");
- the allowed outward actions, from the settings;
- the child facts the plan doesn't carry;
- `PARENT:` set to this session's name. If you don't know your exact name, ask the approver; don't guess from `ListAgents`.

## 6. Messages
- Start `MESSAGES.md`: `slice-msg <SLICE> <parent> <child> release "Slice <id> released: plan <copy>, worktrees <list>."`
- Create the review rounds file if the track uses one.

## 7. Reply
- The folder, the worktrees (repo → branch @ base sha) and the files written.
- **For this parent session:** run `/add-dir <SLICE>` so you can read the child's messages and diff.
- **To start the child:**
  ```
  cd <SLICE> && claude -n <track>-<id> --model sonnet <one --add-dir per source .git dir: --add-dir $ROOT/<repo>/.git>
  ```
  The first prompt is `Start the slice.`. The `--add-dir` entries let the child's commits write to the source clones' `.git`, where a worktree keeps its objects and refs. Use the model the track names; the default is Sonnet.

End with the parent compaction-point line.
