# Slice process: shared rules for parent and child sessions

**Version:** 2, 2026-12-01 (v1 2026-11-30; v2 adds where slices come from, phase gates and fixed TDD). Taken from three tracks that had each been tuned on their own, and merged into one copy.

This file holds the rules every track shares. A track's own `CLAUDE.md` imports it with
`@~/.claude/knowledge/slice-process.md` and adds:
- a **Track settings** block (below), and
- its track facts: repos, paths, build and test commands, architecture rules, pipeline facts, and anything else that names a real system.

If a slice plan disagrees with this file or with the track's `CLAUDE.md`, **stop and ask the approver**. The plan doesn't win on its own. Where a track's `CLAUDE.md` deliberately overrides this file, it says so and gives the reason.

**TDD is fixed.** Every slice goes RED → GREEN → REFACTOR. Writing the tests first, and proving they fail for the right reason, is what keeps the building agent on track. A setting may change how a phase is gated (a local run or a pipeline step) or which test layer comes first. No setting, plan or track override can skip or merge those three phases.

Terms:
- **Approver:** the human who owns the work and answers STOPs. Each track names them in its settings.
- **Parent:** the long-running session that plans, reviews and verifies.
- **Child:** the session that builds one slice.
- **Slice:** one plan, one branch, one reviewable PR per repo.
- `$ROOT` is the parent's folder and `$SLICE` the slice folder.

---

## Track settings

Every track's `CLAUDE.md` has this block, filled in. Where a setting has a default, the track may leave it out.

```
## Track settings (slice-process)
- approver: <name>
- parent session name: <track>-parent-<n>          # the -<n> part goes up by one at each handoff
- plans: <master plan dir under $ROOT>; slice copy: <path in $SLICE>
- slice working copy: worktree (default) — from the parent's clone in $ROOT/<repo> | fresh clone
- slice folder: $ROOT-<suffix> (default; a sibling of $ROOT, never inside it) | <pattern>
- slice id format: <e.g. B3, X2, 5f>; ticket keys in names: no | <prefix>
- commit format: <e.g. feat(<track>-<ID>): <PHASE> — <summary>>
- child AWS access: none (default) | read-only | read-only + dev test data its tests write and clean up
- child deploys to dev: no (default) | at GREEN, after the approver agrees
- parent review: before QA-PREP (default) | after QA-PREP
- team review phase: no (default) | yes — <who reviews, how they're asked>
- PR review command: <headless command line, e.g. claude -p "/review1 <n> --out $SLICE --no-post" --model opus>
- fact-check: on (default) | off (the parent verifies every critic finding itself)
- critic: subagent (default) | headless — <the track's launch section>
- critic brief: <path to the track's attack areas and read list>
- critic round 2: when needed (default) | always
- review rounds file: $SLICE/REVIEW-ROUNDS.md (default) | <section of the plan copy>
- message log at close: keep in $SLICE (default) | copy to <path>
- lessons / observations log: <path>
- ticket source: none (default) | <how to fetch a story, e.g. /get-jira <key>>
- RED test layer: cheapest that shows the behaviour (default) | integration only; unit tests at GREEN
- contract tests: none (default) | at GREEN
- phase gates: local (default) | pipeline — step "<name>" checked with <tool>:
    red before GREEN, green before REFACTOR, green again after REFACTOR is committed
    # use local for repos whose pipeline doesn't run on PRs, or where the tests can run locally;
    # use pipeline where the integration tests can only run in the pipeline
- test-case ids: ask at planning (default) | not used | required — <where the convention is documented>
- UI comparison: none (default) | <command or doc that meets the UI comparison contract>
- parent UI check: none (default) | <how the parent checks the running UI, e.g. a browser MCP pass>
```

---

## Roles

- The approver starts each child by hand, in its slice folder.
- The parent plans, reviews and verifies. It does not write slice code.
- Every slice has a master plan in the parent's folder and a working copy in the slice folder.
- Every slice folder has a child `CLAUDE.md`, which loads automatically. It says "you are a child", names the plan copy, and ends with a `PARENT:` line. `/start-slice` creates it from `~/.claude/knowledge/child-CLAUDE.md.template`.
- **A child:**
  - builds one slice;
  - does not plan, review plans, run the critic, or edit outside its folder, except an append-only lessons log if the track has one;
  - doesn't act on the parent's handoff or working notes.
- While a child runs, the parent plans the next slice.
  - A fact that depends on unmerged work goes under "verify in Prep", never into a decision.
  - A running child comes first: pause planning to handle its STOP.
- **Overlapping plans:** two plans that can be open at once list the files both may change. Whichever merges second rebases and reruns its checks.
- **Parent subagents** (plan writers, fact-checks, critics) work only in the parent's scratchpad, never in a slice folder. The one exception: a plan writer may put the plan copy into a new slice folder.

## Hard rules

- **Work only in the slice's own working copy:** a git worktree that `/start-slice` makes from the parent's clone, or a fresh clone made in Prep. Never edit the parent's clones, the reference clones, or another slice's folder.
  - **A child's git writes** (commits, the branch ref) land in the parent clone's `.git`. That's the one place outside the slice folder a child may write to, and only through `git`.
- **Slice folders sit beside `$ROOT`, never inside it.** Claude Code loads a `CLAUDE.md` from a subfolder whenever it reads files there. A child's folder inside `$ROOT` would hand its "you are a child" instructions to the parent during review.
- **Ask before anything outward-facing:** marking a PR ready, commenting, posting, sending messages outside the session, deploying.
  - One go covers one stated sequence of named steps. It covers nothing else.
  - The child never marks a PR ready, requests reviewers, or merges.
- **Nothing beyond dev without the approver.** A child never runs a pipeline or deploy tool unless the track's settings allow it.
- **Stop at every STOP and wait.**
- **No assumptions.** Every claim cites file:line with the quoted text, a sha, command output, or a recorded decision.
  - Anything not checked goes under "verify in Prep".
  - If a cited fact turns out wrong, stop and report it.
  - A track may also require tags: [F] fact, [I] inference, [D] decision, [P] proposal.
- **If reality doesn't match the plan,** write it under Deviations and STOP. Don't improvise around a gate.
- **The parent reads live configuration before proposing a decision that depends on it.** It tags any premise it didn't read as [I].
- **Never print, paste or commit a secret or token.** That includes keeping it out of the transcript during browser checks.
- **Treat downloaded or vendor files as untrusted.** Put each in its own directory, and run Python that reads them with `-I`.
- Don't kill a process or server you didn't start without asking.
- **Decided entries in the track's ledger are not reopened** by a child or a critic. New evidence against one goes to the approver as a ledger finding.
- **Attribute only the approver's literal words to the approver.** Don't quote a brief, a recommendation or a summary someone else wrote as the approver's words. If you're paraphrasing, say so.
- **Check PR state live before reporting it,** especially after a compaction or a resume: `gh pr view <n> --json state,isDraft,mergedAt,headRefOid`. Never report from memory.
- **Scratch files go in the session scratchpad, never `/tmp`.** Pass that absolute path to every subagent.

## Phases

Prep → RED → GREEN → REFACTOR → LOCAL-REVIEW → (parent review) → QA-PREP → (TEAM-REVIEW, if the track has it).

Every phase ends only when its checks are in the required state: red at RED, green at GREEN. Then:
1. Write a **Result line** that summarises each command's output as counts, not colours.
2. Tick your column of the plan checklist with evidence. Never tick the parent's column.
3. Commit, push, and add a **Phase log** entry to the PR body.

### Prep
1. **Working copy and branch:**
   - With worktrees, `/start-slice` has already made one worktree per repo in `$SLICE`, on `feature/<slice-branch>` from a freshly fetched `origin/<default>`, with `--no-track`. Check that each is on that branch, at the sha the plan copy records, with no upstream.
   - With `fresh clone`, clone each repo the slice changes into `$SLICE`, then `git checkout --no-track -b feature/<slice-branch> origin/<default>`.
   - Either way, `--no-track` stops a bare `git push` from targeting the default branch. Push the first time with `git push -u origin HEAD`.
   - Install dependencies in each working copy. A worktree doesn't share another checkout's `node_modules` or build output.
2. If a slice you depend on hasn't merged, STOP and ask whether to branch from its branch.
3. Get the baseline green before changing anything, or STOP. A red baseline makes RED meaningless.
4. Run each "verify in Prep" step and record the result. If one contradicts the plan, STOP.
5. Run the plan's slice-specific Prep steps.

### RED
1. Write the test list (file, name, happy or sad, what it asserts, why it fails today) into the plan copy.
   - **Continue without stopping** if it matches the approved plan.
   - **STOP** only to add, drop or rename a test, or to change what one asserts. The plan's tests were already approved at plan review.
2. Use the test layer the `RED test layer` setting names. The default is the cheapest layer that can show the behaviour. With `integration only`, RED adds integration tests and nothing else. A failing unit test would break the build before the pipeline reached the integration tests.
3. Each test must fail for the intended reason: an assertion, or a stub that throws `not implemented: <name>`. A failure from an import, build or config error doesn't count. Fix the test or the wiring, not production code.
4. Production code exists only as those stubs.
5. Tests that already existed still pass, except the ones the plan changes.
6. Save the output to `red-*.txt`. Check each failure's message, not just the count.
7. Commit with `--no-verify` only if a pre-commit hook runs the failing tests, and note it in the Phase log.
8. Open a **draft** PR with these sections: Why, What, Decisions, Phase log, How to verify, then the track's own section, then the attribution line from the session's system prompt.
9. **Gate:**
   - With `phase gates: pipeline`, wait until the named step is **red** in the pipeline, and read the step's own test output to confirm each new test fails for the intended reason. Don't go by the run's colour alone.
   - With `local`, the saved local output is the gate.
   - Only then move to GREEN.

### GREEN
1. Write the minimum code that passes and matches the plan's decisions.
   - With `RED test layer: integration only`, add the happy- and sad-path unit tests now.
   - With `contract tests: at GREEN`, add the contract tests now.
2. **Mutation check:** break each new assertion's target once on purpose and record which test run caught it.
   - A mutant nothing catches means a missing test, or an equivalent mutant you explain.
   - **Use `slice-mutate`; never `git checkout` or `git restore` to undo a mutant.** Those discard every uncommitted change in the file, including the GREEN code. See Scripts.
3. Deploy to dev and check in a browser only if the track's settings say so.
4. **Gate:** with `phase gates: pipeline`, wait until the named step is **green** in the pipeline, by raw test counts, before REFACTOR.

### REFACTOR
1. Read the whole diff.
2. Change only what brings it in line with existing repo patterns, and re-read any README you change.
3. Rerun every GREEN check.
4. **Gate:** with `phase gates: pipeline`, commit, push, and wait until the named step is **green** again before LOCAL-REVIEW.

### LOCAL-REVIEW
1. Run the track's PR review command as a separate headless process, one per PR. Grant its permissions up front, and wait for it to exit without editing anything.
2. Check the output path is writable before you start. If the report file is missing, or the log shows a permission prompt or a missing tool, STOP and tell the approver.
3. Answer each finding **Agree**, **Partly** or **Disagree**, with file:line (file line numbers, not diff positions) and evidence.
4. **Fix every Agree without waiting.**
   - STOP only for a Partly or Disagree on a finding rated CRITICAL, HIGH or MAJOR, or for a fix that would change a design decision.
   - Record declined minor findings with the reason; you don't need to ask about them.
5. Later rounds use the review command's update mode.

### Parent review
- The child STOPs for it at the point the track's settings name.
- The parent re-verifies independently, from a clean clone or the running app with its own checks, never on the child's word.
- **For UI work,** with a `parent UI check` set, the parent also exercises the running UI itself. That covers every screen state the plan names, including the ones from a UI comparison.
- Departures the approver needs to accept are collected as **one numbered list** at this STOP, with the approver's actual reply recorded beside each. A departure that changes a decision is raised immediately.

### QA-PREP
1. Check the PR title and body against the final diff.
2. Update the **slice copy** of the plan:
   - Status: `QA-PREP complete — PR #<n>, head <sha>`.
   - Every Result line filled in.
   - The test table matching the code, with extras marked.
   - Every departure, with who accepted it.
3. The parent syncs the master copy.
4. **Pipeline truth is raw test counts,** never a check's colour or an ignore-failures flag. The pipeline must be green before QA-PREP starts.
5. **Test-case ids,** if the plan recorded that the project uses them: every new or changed test carries one, following the documented convention. Placeholders are allowed only where the convention allows them. If the plan doesn't say, ask; don't assume.
6. Append any cross-slice lesson to the track's lessons log.
7. STOP and tell the approver the PR is ready, with its link and head sha.

### TEAM-REVIEW (tracks that have it)
1. After a clean parent review, and with the approver's go, the parent marks the PR ready and asks the named reviewer.
2. The parent sorts the review comments into three kinds: fixes, questions, and decision changes.
3. The **same** child is resumed to make the fixes, and the parent re-verifies them.
4. The approver merges.

### After merge
- The parent confirms the run on the merge commit is green, by raw counts.
- `/close-slice` records the close.

## STOPs and questions

- Ask one question at a time, and wait.
- Lead with your recommendation and a one-line reason. Don't pad with options you wouldn't pick.
- "Usually accepts" is not consent.

## Compaction

Auto-compaction is off; the approver compacts by hand at about 300K. Every turn re-reads the whole context, so a session that carries a whole slice's history pays for it on every later turn and on every resume after a long wait.

**A child compaction point** comes right after:
- a phase's commit, push, Phase log entry and Result line; or
- a STOP, once it's written in the plan copy, logged in `MESSAGES.md` and sent.

**A parent compaction point** comes right after:
- a review round is written and its reply logged and sent;
- a plan's triage is finished;
- a parent review or live check is recorded; or
- the handoff is updated.

At each point, end the turn with this line, values filled in:

```
Compaction point: <phase or R<n>> recorded. If context is over ~300K: /compact keep slice <id>, next phase <phase>, plan <path>, head <sha per repo>, open STOP <§ or none>, PARENT <name>
```

A parent uses `/compact keep role parent, …` with its open slices, plans in review, and the next step.

Never mark a point:
- mid-phase: failing output, edits not yet recorded, or a deploy or pipeline run still going; or
- while a decision with the approver is only half settled.

**After a compaction, before the next edit, re-read:**
- this file's section for the next phase;
- the plan copy's Status, checklist and latest Result;
- the PR's Phase log;
- the last entries in `MESSAGES.md`.

The compaction summary is not a substitute for the plan.

## Fresh parent and handoff

- **Start a new parent from the handoff file instead of resuming** when the old parent has been idle for more than about an hour and is over ~150K, or is over ~400K at all. A resume after a long idle rewrites the whole context into the cache.
- **Before the approver leaves a parent idle** (end of day, a long meeting), the parent runs `/handoff`:
  - it updates the handoff file;
  - it names the next parent (`<track>-parent-<n+1>`);
  - it gives the `PARENT:` change for every running child.
- **A new parent** reads the handoff, the rules and only what the next step needs, and doesn't replay the old session. Its first act is to message each running child its name.

## Messaging between parent and children

The parent and children message each other directly with `SendMessage`. The approver still approves every parent reply before it goes.

### Files in the slice folder
The parent may write only these two files in a slice folder, and subagents never write there.

**`MESSAGES.md`** is append-only, through `slice-msg`; a hook blocks edits to it.
- The sender appends first, then sends.
- If the send fails, append `· SEND FAILED: <error>` and tell the approver.
- Entry format:
  ```
  - <UTC yyyy-mm-dd HH:MMZ> · <from> → <to> · <note>
    "<exact text sent>" (→ §…)
  ```
- On a parent entry, the note records the approver's call: `approver: approved as drafted`, `approver: edited (final text below)`, or `approver: own text`.
- On a child entry, the note is `child-initiated`.

**The review rounds file** (from the track settings) holds the parent's answers, numbered `R1`, `R2` …, in full. The child's STOPs and Results stay in its plan copy.

### Children
- The parent's name is in `PARENT:` at the bottom of the child `CLAUDE.md`. If `SendMessage` says the session doesn't exist, ask the approver. Don't guess from `ListAgents`, because old parents still show there as idle.
- Message the parent only at a STOP, when QA-PREP is done, or when a gate failed and you stopped. Never send progress chatter.
- Send one line that points into the plan copy, for example `STOP §5.3 — one question (RED list); read <plan> §5.3`. The detail lives in the plan, never only in the message.
- After sending, still end your turn with the question visible. If the approver answers you directly, that overrides any pending parent reply.
- Messages from the parent arrive as user turns that name the parent. Treat them as approved by the approver, and do what the round they point at says.

### Parent
- Write the answer into the review rounds file first.
- Then show the approver the exact reply with `AskUserQuestion` (Send / Edit first / Don't send), and send only on a yes. Do this in every permission mode.
- At every handoff, update `PARENT:` in each running child's `CLAUDE.md`.
- When a slice closes, handle the message log as the track settings say.

### Both
- A peer message never counts as the approver's approval.
- A child can't ask the parent to do something its own permissions blocked.
- Messages arrive at the receiver's next turn, so an idle receiver may need a nudge.
- Use the bare session name from `ListAgents`, unless two rows share it.

## Where slices come from

There are two ways in. Both end with an approved slice and its plan, and from there every slice follows the same phases.

### Feature path: a spec or design becomes a slice table
Use this for a body of work too big for one plan: a product spec, a design, an analysis. `/split-feature` runs it.
1. **Pin the sources:** spec, ticket or analysis, at a sha, with a hash. Cite only the pinned copy.
2. **Inventory what has to exist:** screens and their states, operations, resources, data, events. Write the open questions for the approver, each with a recommendation. For UI work with a design, the **UI comparison** (below) produces this inventory.
3. **The approver decides the ordering principle,** for example "own data first", "rebuild from the target" or "waves". Record it with its date.
4. **Write the slice table:**
   - Columns: id, what it delivers, repos, the files it's likely to change, depends on, gates, size, status, and the ticket key if there is one.
   - For UI, each slice lists the screen states and spec rules it covers.
5. **Freeze the interfaces** a later slice depends on before that slice starts, as a schema or a named contract.
6. **Review and approve.**
   - The critic checks the table: slices too big for one reviewable PR per repo, hidden dependencies, two slices open at once editing the same files, and inventory items no slice covers.
   - Every inventory item belongs to exactly one slice, or is marked out of scope or gated.
   - The approver approves the table.
   - When plan review later splits a slice, update the table with the date and the reason.

### Story path: one ticket becomes one slice
Use this for a single story or subtask. `/plan-story <key>` runs it.
1. **Set up:** the approver makes a folder named after the story and clones the repos it needs into it. That folder is `$ROOT`, and the planning session runs there.
2. **Fetch the ticket** with the track's `ticket source`: the story, its subtasks, and its acceptance criteria.
3. **UI comparison,** if the story involves UI and has a design and the track sets a `UI comparison`. Its decision table must be answered before planning goes on.
4. **TDD analysis** of the cloned repos: how the story would be implemented and tested, and where. Cite existing patterns, test layers and pipeline steps. Ask whether the project uses test-case ids, and record the answer.
5. **The plan,** to the outline below. A story is **one slice by default**; each subtask usually maps to one repo and one PR in that slice. If the plan is too big for one reviewable PR per repo, propose a split, with a new subtask for each new slice. Creating a subtask is outward-facing, so the approver approves it first.
6. **The full plan review** (below), on every story plan.
7. The planning session **becomes the story's parent.** It releases the plan with `/start-slice`, answers the child's STOPs, does the parent review and runs `/close-slice`. It lives for one story, and the fresh-parent rule still applies.
   - `/start-slice` makes the child's folder beside the story folder (`<KEY>/` → `<KEY>-child/`), with one worktree per repo taken from the clones in the story folder.
   - Your clones in the story folder stay on the default branch, for the parent's review.

### UI comparison (contract)
The core defines what this step takes and produces; each track says how it runs it (`UI comparison` setting). Run it when the work has UI and a design.
- **Inputs:** the spec and ticket, pinned at a sha; the design source, pinned at a version; and the capture conditions (viewports, clock, time zone, locale).
- **Outputs:**
  1. **A list of screen states:** one per state, not per page. Each has an id, personas and viewports.
  2. **Rules:** each one a verbatim quote from the spec, its line number found from the quote (never typed in by hand), the screens it applies to, and a mechanical check or "manual".
  3. **A check report:** pass, fail or manual for each rule.
  4. **A comparison report:** prototype bugs the build must not copy; questions for the approver, each with a recommendation; and features in the design that the ticket doesn't mention, each marked take it, leave it out, or ask.
  5. **A decision table** (D1…Dn), each decision with its source, marking "our choice" where the spec is silent.
- **Where the outputs go:** the plan quotes the decision table. The screen states set what the UI tests and the parent UI check must cover. On the feature path, the slice table groups screen states and rules into slices.
- The machine only matches text; judgement goes in the report, and decisions go to the approver.

## Writing a slice plan

The `plan-writer` agent writes plans; `/plan-slice` and `/plan-story` run it. A plan has:
- **A header:** slice id, scope, dependencies, Status.
- **Decisions:** `# | Decision | Reason | Facts`. Facts quote the cited text. A bare line number isn't enough, because a line can say something other than what the plan claims and still pass review.
- **Verify in Prep:** a command for each item. Every [I] claim needs a row here.
- **Tests:** exact names per file, happy and sad, then a summary table. Give each test's layer (integration, unit or contract) and the phase that adds it.
- **Gates:** for each phase, the command or pipeline step that proves it, and the state it must reach.
- **Test-case ids:** whether the project uses them, and the convention, or "not used".
- **Phases:** slice-specific steps only. The common steps are in this file.
- **Frozen design:** what is in scope, and what is explicitly not.
- **Proved only live:** what no local test can show, and who checks it.
- **Parent-only steps.**
- **Deviations** and **Progress notes,** which start empty. Keep progress notes terse: what's done, shas, run ids, what's next.
- **The track's own sections** (acceptance, operations, data, deploy, …).
- **Size:** one reviewable PR per repo. Split independent parts.

## Plan review

Every plan gets independent review before it's released to a child, and before the approver sees its open items. `/plan-slice` runs the whole loop.

1. **Snapshot.** Before any review starts, save the plan as `<plan>.fc1.md` beside it, with `slice-snap save`. The track folders are not git repos, so this snapshot is the only record of what the reviewers saw.
2. **Fact-check and critic, in parallel.**
   - **`plan-fact-check`** (Sonnet) re-checks every citation against its source at the cited sha, and re-runs every command the plan quotes. The work is mechanical and Sonnet is cheaper per token. A track with `fact-check: off` skips it, and the parent checks each critic finding itself.
   - **`plan-critic`** (Opus) disputes the plan using the track's critic brief. It doesn't read the writer's reasoning: research proposals, the writer's session, the handoff, or parent notes. A track with `critic: headless` launches it as the track describes.
3. **Triage.** The parent rules on every finding:
   - **Accepted** (with a link to the change), **Rejected** (with evidence), **Partly**, or **Escalated**.
   - The parent checks each finding against its source itself, never on the reviewer's word.
   - Disagreements, and anything that would change one of the approver's decisions, go to the approver as one numbered list.
4. **Apply.**
   - The parent makes wording, citation and line-number fixes itself, and any other fix that doesn't change a decision, a test or the scope.
   - Changes to a decision, a test or the scope go to the **original writer** by `SendMessage`.
   - Never start a new "revise" or "apply fixes" agent: each new agent re-reads the whole context.
5. **Re-verify, changed lines only, once.**
   - The prompt carries the output of `slice-snap diff <plan>` inline, plus the ids of the decision rows the diff touches and the sources those rows cite.
   - It says: "Check only the changed lines and the rows listed. Do not read the rest of the plan, the rules, or sources the listed rows don't cite. If a changed row depends on an unchanged one, read that one row only."
   - The parent fixes what it finds and records it under Triage.
   - Measured: a diff-only re-verify cost about an eighth of one that re-read the whole plan, and less than the first fact-check.
6. **Critic round 2** runs only if a BLOCKER changed the plan's shape, the approver asks, or the track's settings say `always`. It is a **delta round**:
   - the critic gets its R1 review with the verdicts, the diff since the R1 snapshot, the sources the changed lines cite, and only the ledger entries added since R1;
   - it doesn't re-read the whole plan;
   - it may accept each verdict or rebut it with new evidence, once;
   - anything still disputed goes to the approver, with both positions in a few lines.
7. **Release.** A plan goes to a child only when every finding is closed. Its Status names the clearing round.
8. A finding that shows a pattern rather than a one-off goes to the lessons log, and may become a rule here.

**Severity**, used by the critic and by the parent's triage:
- **BLOCKER:** the child would build the wrong thing, can't finish, or a check couldn't catch the defect.
- **MAJOR:** a wrong or unproven claim the slice relies on.
- **MINOR:** clarity, a missing tag, a weak test.
- **NOTE:** worth knowing; no change needed.
- **LEDGER:** new evidence against a decided entry. It goes to the approver.

## Agents, commands and scripts

| Piece | What it does |
|---|---|
| `plan-writer` agent (Opus) | Writes one slice plan to the outline above |
| `plan-fact-check` agent (Sonnet) | Mechanical citation and command check; also handles the diff-only re-verify |
| `plan-critic` agent (Opus) | Disputes a plan, following the track's critic brief |
| `/split-feature <sources>` | Feature path: pinned sources → inventory → slice table → critic → approval |
| `/plan-story <key>` | Story path: ticket → UI comparison if needed → TDD analysis → plan → review |
| `/plan-slice <id>` | Runs write → snapshot → fact-check and critic → triage → apply → re-verify |
| `/start-slice <id>` | Creates the slice folder, copies the plan in, writes the child `CLAUDE.md` with `PARENT:`, prints the start line |
| `/handoff` | Updates the handoff, names the next parent, gives the `PARENT:` updates |
| `/close-slice <id>` | Confirms the merge and CI live, sets the plan to Merged, logs and messages the close |
| `slice-msg` | Appends a correctly formatted entry to `MESSAGES.md` |
| `slice-snap save / diff` | Takes the snapshot before review, and prints the diff for the re-verify |
| `slice-mutate start / restore` | Backs up a file before a mutant, then restores it and checks it's byte-identical |
| hooks | Block edits to `MESSAGES.md`, writes to `/tmp`, and model overrides on these three agents |

The model is set in each agent's definition, so a parent never passes `model:` for them, and a hook blocks it if it tries.
