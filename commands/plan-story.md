---
description: Story path — turn one ticket into a reviewed slice plan (fetch ticket → UI comparison if needed → TDD analysis → plan → review loop), per ~/.claude/knowledge/slice-process.md
argument-hint: "<ticket-key> [--skip-fetch]"
allowed-tools: Agent, SendMessage, Read, Write, Edit, Glob, Grep, Bash, AskUserQuestion, Skill
---

You are the **parent** for ticket `$ARGUMENTS`. This session plans the story, and then oversees its child until the story closes. Follow `~/.claude/knowledge/slice-process.md`, "Story path" and "Plan review", together with the track's `CLAUDE.md` and its Track settings, if the folder has one. If there's no track `CLAUDE.md`, ask the approver for the settings that matter here: ticket source, RED test layer, contract tests, phase gates, UI comparison, and parent UI check. Record the answers in the plan's header.

`$ROOT` is the current folder: the approver has named it after the story and cloned the needed repos into it. Don't clone or move repos without asking.

## 1. Ticket
Fetch the story with the track's `ticket source`, for example `/get-jira <key>`, unless `--skip-fetch` says it's already in context. Fetch each subtask too. Record:
- the summary and the acceptance criteria, quoted;
- the subtasks, and the repo each one maps to;
- any linked design (a link, a version, a prototype) and any linked spec.

## 2. UI comparison (only if needed)
Run this step only if the story involves UI, it links a design, and the track sets a `UI comparison`. Run the comparison the setting names, and check its outputs against the contract in the core: screen states, rules, a check report, a comparison report and a decision table.
- **STOP** with the comparison report's questions, one at a time, recommendation first.
- Record the approver's answers in the decision table, in their own words.

Planning continues only once the decision table is answered.

## 3. TDD analysis
Analyze the cloned repos to work out how the story would be implemented and tested. For each repo:
- **Where it changes:** files and functions, and the existing pattern it follows, cited file:line with the quoted text.
- **Test layers:** where the integration, unit and contract tests live, how they run, and which ones can only run in the pipeline. Cite the pipeline step by name.
- **The phase gates** that apply. A repo whose pipeline doesn't run on PRs is gated locally. One whose integration tests can only run in the pipeline is gated on that step.
- **The happy- and sad-path behaviours** the acceptance criteria need.
- **Test-case ids:** ask the approver whether this project uses them. If it does, find where the convention is documented and cite it. Record the answer.
- **Open questions,** each with a recommendation.

Show the analysis to the approver and STOP for corrections before writing the plan.

## 4. Plan
Dispatch `plan-writer`, without passing `model`. Give it:
- the ticket key and the quoted acceptance criteria;
- the analysis;
- the decision table, if there is one;
- the track `CLAUDE.md`, or the settings you recorded;
- the plan path (`$ROOT/<key>-plan.md`, unless the track names another);
- the scratchpad's absolute path.

The plan follows the core outline and must include:
- **Prep:** a branch per repo, `git checkout --no-track -b <branch> origin/<default>`.
- **RED:** happy- and sad-path tests at the layer the settings name, each one failing for a stated reason. A draft PR opened after RED.
- **GREEN:** the code, plus the unit and contract tests if the settings put them here.
- **REFACTOR:** the whole diff, changed only to match existing patterns.
- **LOCAL-REVIEW:** the track's review command, run as a separate process.
- **QA-PREP:** test-case ids if they're used, the PR title and body, and the plan's Status.
- **Gates:** the gate for each phase, with its step name or command.
- **Decisions:** each with its reason and the quoted facts behind it, with no assumptions. Anything unverified goes in a "Verify in Prep" row.
- **Split:** if the story is too big for one reviewable PR per repo, a proposed split, with a new subtask per extra slice. **Don't create subtasks**; list them for the approver.

## 5. Review
Run `/plan-slice <key> --from-review` from step 2 onward: snapshot, fact-check and critic, triage, apply, and the diff-only re-verify. Every story plan gets the full loop.

## 6. Present
Give the approver:
- the plan path;
- **the names of the happy- and sad-path tests, by repo and layer;**
- the gates;
- any proposed subtasks;
- what Prep still has to verify.

Then STOP for approval. Once approved, release it with `/start-slice <key>`.
