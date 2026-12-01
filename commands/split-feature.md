---
description: Feature path — turn a pinned spec/design/analysis into an approved slice table (inventory → ordering → slices → critic → approval), per ~/.claude/knowledge/slice-process.md
argument-hint: "<spec, design or analysis path(s)> [--table <path>]"
allowed-tools: Agent, Read, Write, Edit, Glob, Grep, Bash, AskUserQuestion, Skill
---

You are the **parent** breaking a feature into slices. Follow `~/.claude/knowledge/slice-process.md`, "Feature path", together with the track's `CLAUDE.md` and its Track settings. The sources are in `$ARGUMENTS`. The slice table is written to `--table`, or else to `$ROOT/features/README.md`.

## 1. Pin the sources
- Copy each source verbatim at a sha into `$ROOT`, and record the sha and the sha256.
- From here on, cite only the pinned copies, by line.

## 2. Inventory
List everything that has to exist: screens and their states, operations, resources, data, events. Each item gets an id and the source line it comes from.
- **For UI with a design:** if the track sets a `UI comparison`, run it. Its screen states and rules become the UI inventory, and its decision table must be answered before step 4.
- **Open questions:** one at a time to the approver, recommendation first. Record each answer in the approver's own words.

## 3. Ordering principle
Propose how to order the work, for example "own data first", "rebuild from the target", or "waves", with a one-line reason. The approver decides. Record the decision with its date.

## 4. Slice table
Columns: `id | delivers | repos | likely files | inventory items | depends on | gates | size | status | ticket`.
- Each slice is one reviewable PR per repo, with its tests stated.
- Every inventory item is in exactly one slice, or marked `out of scope` or `gated` with the reason.
- Name each **interface** a later slice depends on (a schema, an event, an API), and the slice that freezes it.
- Name the **overlap**: slices that may be open at the same time and would edit the same files.

## 5. Review
Dispatch `plan-critic`, without passing `model`. Give it the table, the inventory, the pinned sources and the track's critic brief, and ask it to check:
- slices too big for one PR;
- dependencies the table doesn't show;
- overlap between slices open at the same time;
- inventory items no slice covers;
- interfaces that aren't frozen before their consumers start;
- an order that contradicts the approved principle.

Triage every finding as in "Plan review", applying the fixes yourself.

## 6. Approve
Show the approver the table, the coverage counts (items per slice, plus out of scope and gated), and the open risks. STOP for approval.
- After approval, set the table's Status to `Approved <date>`.
- Each row then goes to `/plan-slice <id>`.
- If plan review later splits a slice, add the new rows with the date and the reason, and keep the old row, struck through.
