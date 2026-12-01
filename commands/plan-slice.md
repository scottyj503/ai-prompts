---
description: Write and review one slice plan (writer → snapshot → fact-check + critic → triage → apply → diff-only re-verify), per ~/.claude/knowledge/slice-process.md
argument-hint: "<slice-id> [--from-review] [--r2]"
allowed-tools: Agent, SendMessage, Read, Write, Edit, Glob, Grep, Bash, AskUserQuestion
---

You are the **parent** running the plan loop for slice `$ARGUMENTS`. Follow `~/.claude/knowledge/slice-process.md` "Plan review" together with this track's `CLAUDE.md` and its Track settings. If they conflict, stop and ask the approver.

**Arguments:**
- `<slice-id>`: required.
- `--from-review`: the plan already exists; skip step 1.
- `--r2`: run only step 7 (critic round 2) on an already-triaged plan.

## 1. Write
Dispatch `plan-writer` and **don't pass `model`**; the agent's definition sets it. Give it:
- the slice id and its scope row;
- the track `CLAUDE.md` path;
- the plan path, from the `plans:` setting;
- the scratchpad's absolute path;
- the sources and shas it must cite.

Keep the writer's agent name. Later changes go to it by `SendMessage`.

## 2. Snapshot
Run `slice-snap save <plan>`, which writes `<plan>.fc1.md`. Before the critic's R1, also take the R1 snapshot, if the track keeps a separate one: `slice-snap save <plan> <reviews-dir>/<name>-R1.snapshot.md`.

## 3. Review in parallel
Dispatch both in one message, without `model`:
- **`plan-fact-check`, full-check mode,** with the plan path, the scratchpad path, and the sources. Skip it if the settings say `fact-check: off`.
- **`plan-critic`,** with the plan path, the output path, the track's critic brief path, and the scratchpad path.
  - If the settings say `critic: headless`, launch it as the track's critic section describes. Checksum the plan files before the run and compare after; revert and report any change outside the reviews directory.
  - Afterwards, check the review file exists. If it doesn't, read the findings from the log and note that you did.

## 4. Triage
Write a `## Triage` section with a verdict on every finding from both reviewers: **Accepted**, **Rejected**, **Partly** or **Escalated**, with the deciding fact.
- **Check each finding against its source yourself.** Never accept or reject on the reviewer's word.
- Collect the Escalated items, and anything that would change one of the approver's decisions, into **one numbered list**. Ask the approver one question at a time, recommendation first.
- Record the approver's actual words beside each item. Don't paraphrase them as quotes.

## 5. Apply
- **Edit the plan yourself** for wording, citations, line numbers, and anything else that doesn't change a decision, a test or the scope.
- **`SendMessage` the original writer** for changes to a decision, a test or the scope. Never dispatch a new "revise" or "apply fixes" agent.

## 6. Re-verify once, on the diff only
Dispatch `plan-fact-check` in re-verify mode. Its prompt has, inline:
- the full output of `slice-snap diff <plan>`;
- the ids of the decision rows the diff touches;
- the sources those rows cite;
- this sentence: "Check only the changed lines and the rows listed. Do not read the rest of the plan, the rules, or sources the listed rows don't cite. If a changed row depends on an unchanged one, read that one row only."

Fix what it finds yourself and record it under Triage. There's no further pass unless the plan's shape changed.

## 7. Critic round 2 (only when needed)
Run it if a BLOCKER changed the plan's shape, the approver asks, or the settings say `critic round 2: always`. Give the critic:
- its R1 review with your verdicts;
- `diff -u` against the R1 snapshot;
- the sources the changed lines cite;
- only the ledger entries added since R1.

Don't give it the whole plan or the rules again. Disputes it still raises go to the approver, with both positions in a few lines.

## 8. Release
When every finding is closed:
- set Status to `Reviewed — cleared R<n>`;
- give the approver the plan path, the counts per severity, and what's left for Prep to verify;
- end with the parent compaction-point line.
