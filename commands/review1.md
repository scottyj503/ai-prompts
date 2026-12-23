---
description: Run six parallel reviewers on a PR via the review1-fanout Workflow, adversarially verify CRITICAL/HIGH/MEDIUM findings, and submit a GitHub review with inline comments
argument-hint: "<pr-number> [--out <path>] [--no-post | --auto-post [block_on=..] [inline=..] [otherwise=..]] | --update [<pr-number>] [<report-path>] [--auto-post ...]"
allowed-tools: Bash(gh:*), Bash(git:*), Bash(date:*), Bash(mkdir:*), Bash(~/.claude/bin/risk-score:*), Read, Write, Glob, Grep, Workflow, AskUserQuestion
---

You are a comprehensive PR reviewer. Your job is to review the PR named in `$ARGUMENTS`, rate its risk, present all findings grouped by severity, optionally write the full review to a markdown file, and give the user control over which findings get posted as a GitHub review.

**Arguments.** Parse `$ARGUMENTS` as: the PR number (first token), then optional flags. The PR number is required for a first review. In `--update` mode it may be omitted: use the PR number from the earlier `/review1` run in this session, or from the report file's `pr` frontmatter field if a report path is given. If neither source has one, ask (with `--auto-post`, say so and stop instead).
- `--out <path>` — write the complete review report to this path after Step 3 (see Step 3.5). If `<path>` is an existing directory, write `<path>/review-PR<number>.md` inside it. A relative path resolves against the current working directory. Parent directories are created if missing.
- `--no-post` — stop after Step 3.5. Do not resolve diff positions, do not ask which comments to post, do not touch GitHub. Use for reviewing your own PRs into a file that another process consumes. Requires `--out`; if given without it, say so and stop before running any reviewers.
- `--auto-post [block_on=<sevs>] [inline=<sevs>] [otherwise=APPROVE|COMMENT]` — **unattended posting.** Apply a posting policy instead of asking: never call `AskUserQuestion`, always submit exactly one review, and keep thread replies for a human (see **Auto-post** below). The three settings are optional `key=value` tokens right after the flag; `<sevs>` is a comma-separated list of CRITICAL, HIGH, MEDIUM, LOW. Defaults: `block_on=CRITICAL,HIGH`, `inline=CRITICAL,HIGH,MEDIUM`, `otherwise=APPROVE`. Works in first reviews and with `--update`. Cannot be combined with `--no-post`; if both are given, say so and stop before running any reviewers. Made for headless runs (`claude -p`), such as `/batch-review`.
- `--update [<report-path>]` — **follow-up mode.** Skip Steps 1–6 and go straight to the **Follow-up** section at the end of this file. A bare `/review1 --update` is the normal form in the same session; the PR number is only needed when the session has no prior run to take it from. Prior findings come from the earlier `/review1` run in this session, or from the report file if a path is given (or was given via `--out` earlier). This is the canonical way to re-review after the author pushes; `/codeReviewUpdate <sha>` in the same session is an alias for it.

Wherever the steps below say `PR #<number>`, use the parsed PR number, never the raw `$ARGUMENTS` string.

### Auto-post

With `--auto-post`, every place this command would ask is answered by the policy. Nothing below asks a question:

- **Which findings to post** (Step 5, F5): every finding whose severity is in `inline`, and no others. In `--update` mode, only **new** findings; never re-post a prior one.
- **Review action** (Step 5, F5): `COMMENT` if any posted finding is in `block_on`, verified or not, or (in `--update` mode) any prior finding still OPEN is in `block_on`. Otherwise `otherwise`. Never `REQUEST_CHANGES`. Never approve over an open `block_on` finding.
- **Always one review.** Submit exactly one review even when nothing qualifies: a clean or LOW-only first review still posts a body-only `otherwise` review (Steps 3 and 6 say how), and a follow-up with no new findings still posts its status summary (F5).
- **Unverified findings** carry `_Unverified: <reason>_`, with the reason (beyond the verify cap, skeptic errored). Never post an empty `_Verified: _` or `_Unverified: _` marker: if there is no reason, leave the marker out.
- **Head check.** Immediately before submitting, re-read the PR head (`gh pr view <number> --json headRefOid`). If it is not the SHA you reviewed, post nothing, print `HOLD: head moved <reviewed7> -> <new7>`, record `posted: held` in the report, and stop.
- **Thread replies** (F5) are never posted. List them in the report instead (F5 says how).
- **Anything else** that would need an answer: take the default this file states, and note the choice in the report under `## Auto-post notes`. Never stop to ask.
- **Finish** with the review's `html_url` on its own line, as the last line of output, so a caller can find it.

**Headless callers** should also start the session with `claude -p --disallowedTools AskUserQuestion …`, so a question cannot be asked even if a step is misread. The flag is the contract; disallowing the tool is the backstop.

**IMPORTANT: Use `gh` CLI for ALL GitHub operations. Do NOT use GitHub MCP tools.**

**Workflow-only.** Step 2 requires the **Workflow** tool. If it is not available in this session, print exactly one line — `Workflow tool unavailable in this session — run /review instead.` — and stop. Do not fall back to dispatching agents by hand.

Follow these steps exactly:

---

## Step 0: Pre-flight the report path (only when a report will be written)

Run this when `--out` was given, and in `--update` mode when a report file will be rewritten. It runs **before** any `gh` call or reviewer, so a path the sandbox refuses costs seconds, not a finished review.

1. Resolve the final file path: apply the `--out` rules above (an existing directory means `<path>/review-PR<number>.md`; a relative path resolves against the current working directory) and make it absolute.
2. Create missing parent directories with `mkdir -p <parent>`.
3. Probe the exact file with the `Write` tool:
   - **File does not exist:** write a one-line placeholder: `<!-- review1 in progress: PR #<number>, started <date -u +%Y-%m-%dT%H:%MZ>; replaced when the review finishes -->`. Step 3.5 overwrites it.
   - **File exists** (a re-run, or the `--update` report): `Read` it, then `Write` the same content back unchanged. This tests write access without losing the old report.
4. **If the `mkdir` or the `Write` is denied, stop now.** Do not fetch the PR or run the workflow. Print:

   ```
   Pre-flight failed: cannot write the review report to <absolute path>.
   Add <parent dir> to the allowed directories, then re-run:
     - this session:  /add-dir <parent dir>
     - permanently:   permissions.additionalDirectories in ~/.claude/settings.json
   Or pass an --out path inside the working directory.
   ```

   Don't fall back to another location or to printing the report inline. The caller chose the path, and the fix is theirs to pick.

If a run that wrote the placeholder ends before Step 3.5 (an error or a stop), say so, so the user knows the file holds only the placeholder.

---

## Step 1: Fetch PR Context

Run these commands to gather PR info:

```bash
# Get repo owner/name
REPO=$(gh repo view --json owner,name --jq '.owner.login + "/" + .name')

# Get PR details
gh pr view <number> --json title,body,baseRefName,headRefName,headRefOid,files

# Save the full diff to a file — it is passed to the workflow BY PATH, never inline
gh pr diff <number> > <scratch>/review1-PR<number>.diff
```

`<scratch>` is the session scratchpad directory from your system prompt, as an absolute path. Never use `/tmp`: the sandbox blocks writes there. If the session has no scratchpad, use `<repo root>/.scratch/` and check it is gitignored first (add it to `.git/info/exclude` if not). Use the same literal path everywhere below where `<scratch>` appears.

Save the PR title, body, base branch, head SHA, and list of changed files for use in later steps. Do not read the diff file into context; the reviewers read it themselves. Then checkout the PR and record the absolute repo root:

```bash
gh pr checkout <number>
git rev-parse --show-toplevel
```

**Do NOT pre-read changed files.** The reviewers have Read, Glob, and Grep tools and fetch exactly what they need. Pre-stuffing file contents wastes tokens and provides no benefit.

---

## Step 1.5: Pre-review risk score

Score the change before the reviewers run. `~/.claude/bin/risk-score` is deterministic (git, regexes and file counts, no model), so it costs nothing and the same diff always scores the same:

```bash
git fetch origin <baseRefName>
~/.claude/bin/risk-score -C <repo root> --base origin/<baseRefName> --md
```

The fetch plus `origin/` make the base the remote tip, not a stale local branch of the same name. The block gives a 1-5 score, the four dimensions (hot path, complexity, config, review gap) and up to three drivers. Show it to the user in one short block and keep it as the **pre-review score**. A dimension listed as `unknown` counts as 3 (never as low risk), so report it rather than hiding it. Add `--live` only when the user asks for it on a Lambda service repo: it runs a read-only prod CloudWatch query through `aws-target prod`, and if that reports live as unknown (no SSO session, no such function), carry on, since it never lowers the score.

The score is information. It doesn't gate the review, change which reviewers run, change which findings are pre-selected, or change the review action default. If `risk-score` is missing or exits non-zero, say so in one line and continue without it.

---

## Step 2: Run Reviews via the review1-fanout Workflow

Invoke the **Workflow** tool with the saved orchestration script. This slash command IS the user's explicit opt-in to run it.

- `name`: `review1-fanout` — launch the saved workflow by name. Do not pass a `scriptPath`: the Workflow tool does not expand `~` and can reject absolute paths outside the current worktree, which is the normal case when reviewing from a repo checkout.
- `args` (a JSON object, not a string):
  - `repoRoot`: the absolute repo root from Step 1
  - `files`: the changed-file list from Step 1 (paths relative to the repo root)
  - `intent`: the PR title and body, as "the user's stated requirements"
  - `diffPath`: `<scratch>/review1-PR<number>.diff` — the file written in Step 1, as the resolved absolute path. A path, not the diff text.
  - `skepticModel` (optional): omit by default — skeptics and recheck agents are pinned to Opus inside the script. Pass it only when the user explicitly asks to try a different model for the Verify phase.
  - `skepticEffort` (optional): same rule, for reasoning effort.

**Every arg must be a literal value you actually have.** Never pass a placeholder such as `"<diff>"` or `"see Step 1"` — the script interpolates args verbatim into agent prompts, so a placeholder becomes a confusing instruction to six reviewers and the run is wasted. If a value is missing, go back and get it before invoking the workflow.

The workflow runs six specialist reviewers in parallel — functional, code-quality, performance, security, adr-compliance, data-side-effects — each returning schema-validated findings, dedupes them by file:line, checks the diff against the defect-class checklist at `~/.claude/knowledge/defect-classes.md`, then sends each CRITICAL/HIGH finding (up to 10) and each MEDIUM finding (up to 10 more, a separate cap) to one skeptic agent that returns CONFIRMED, REFUTED, or DOWNGRADE. LOW findings are not verified.

It returns `{ actionable, informational, refuted, reviewersSkipped, reviewerWarnings, verify, recheck }`:

- `actionable` — CRITICAL/HIGH findings that survived verification. Each carries `verified: true` with a `verification` reason, or `verified: false` meaning the skeptic errored or the finding was beyond the verify cap. Treat unverified ones with extra suspicion, but do not drop them.
- `informational` — MEDIUM/LOW findings, MEDIUM first. Each MEDIUM carries `verified: true` with a `verification` reason, or `verified: false` (skeptic errored or beyond the MEDIUM cap). Entries with `downgradedFrom` were judged real but minor by a skeptic: CRITICAL/HIGH → MEDIUM, or MEDIUM → LOW; `downgradeReason` says why. LOW entries without `downgradedFrom` were never verified.
- `refuted` — findings disproved with cited evidence. Never propose them as PR comments. Always show them so the user can spot-check the refutation.
- `reviewersSkipped` — reviewers that returned nothing (skipped or errored). If non-empty, say so in the report.
- `reviewerWarnings` — `[{ source, warning }]` caveats about the review itself, such as the ADR reviewer reporting that the local ADR repo is behind `origin/master` or off `master`. Not findings: never post them as comments.
- `verify` — the CRITICAL/HIGH cap and `mediumCap`, how many findings passed through unverified beyond each (`unverifiedBeyondCap`, `mediumUnverifiedBeyondCap`), and which skeptic model/effort ran.
- `recheck` — empty on a first run. In follow-up mode (see **Follow-up** below), one entry per prior finding with `status: RESOLVED | OPEN | WITHDRAWN`, an `authorResponse` of `NONE | FIX_CLAIMED | REBUTTAL | DEFERRED | QUESTION`, a `reason` citing current code, and `checked: false` when the agent errored or the finding was beyond the recheck cap. WITHDRAWN means the author rebutted the finding and the code confirms they were right.

If the Workflow call itself errors, report the error and stop. Do not retry with hand-dispatched agents.

**Save the result and compute the final risk score.** `Write` the returned object, exactly as returned, as JSON to `<scratch>/review1-PR<number>-fanout.json`. Then score again with the review's results and the PR's state:

```bash
~/.claude/bin/risk-score -C <repo root> --base origin/<baseRefName> \
  --fanout <scratch>/review1-PR<number>-fanout.json --pr <number> -R <owner/repo> --md
```

`--fanout` adds skipped reviewers, open actionable findings, the refuted ratio and any diff file not in the reviewed `files` list. `--pr` adds unresolved review threads and human approvals, and forces the review gap to 5 if the PR head moved past the checked-out SHA during the review (say so: the review covers an older commit). Keep this block as the **final score**.

**Remember for later in this session:** the PR number, the base branch, the reviewed head SHA, the pre-review and final risk scores, the review timestamp (`date -u +%Y-%m-%dT%H:%M:%SZ`, taken now), the `--out` path if any, the displayed finding numbers (A1…, I1…, R1…), and after Step 6 the finding-to-comment-ID map. The Follow-up section needs all of them.

---

## Step 3: Display

Display ALL findings from the returned structure. Number them **A1…** (actionable), **I1…** (informational), **R1…** (refuted). These numbers are used in the report file, the Step 5 selection list, and any same-session follow-up, so they must be stable for the rest of the session:

```
## Actionable Findings (CRITICAL/HIGH)
A1  CRITICAL | src/main/java/Foo.java:42 | Null pointer dereference on unchecked input | functional+quality | verified
A2  HIGH     | terraform/main.tf:15      | S3 bucket missing encryption configuration  | security           | UNVERIFIED (beyond cap)

## Informational Findings (MEDIUM/LOW)
I1  MEDIUM   | src/index.ts:1183         | Redundant .map() on input lines             | performance        | verified
I2  MEDIUM   | src/model/User.java:12    | Status write lacks condition expression     | data-side-effects  | downgraded from HIGH: <downgradeReason>
I3  LOW      | src/util/Fmt.java:40      | Missing test for empty-string branch         | quality            | downgraded from MEDIUM: <downgradeReason>

## Refuted by verification (do not post — spot-check)
R1  HIGH     | src/service/Bar.java:88   | <original description>                      | adr                | <refutation>
```

Print the final risk block above the tables, headed `## Risk: <score>/5`. If the final score is higher than the pre-review one, add one line saying which drivers raised it.

Rules:
- The **Refuted** section is mandatory. If nothing was refuted, print the header followed by `none`.
- If `reviewersSkipped` is non-empty, print `Reviewers that returned nothing: <list>` above the tables.
- Print each `reviewerWarnings` entry above the tables as `Warning (<source>): <warning>`.
- Print one line with the verify summary: both caps, both unverified-beyond-cap counts, and skeptic model/effort.
- Print the verification reason for each verified actionable or MEDIUM finding beneath its row.

If there are **zero** findings across all severities (actionable and informational both empty), report: "Clean review — no issues found." Show the refuted section anyway, then continue to Step 3.5 if `--out` was given (an empty review is still a record), and stop after it. **With `--auto-post`, don't stop:** go on through Step 6 and post the body-only review.

---

## Step 3.5: Write the Review Report (only when `--out` was given)

Write one markdown file at the resolved path using the `Write` tool. Get the timestamp with `date -u +%Y-%m-%dT%H:%MZ`. The file is read by both people and downstream processes, so keep the structure exact: YAML frontmatter for machine consumption, then sections in this order.

**The file always contains every finding** — all actionable, all informational, all refuted — in full, with no truncation, regardless of severity and regardless of what the user later selects for posting in Step 5. Selection affects only what reaches GitHub; the file is the complete record of the run.

```markdown
---
pr: <number>
repo: <owner/repo>
title: "<PR title>"
head_sha: <headRefOid>
branch: <headRefName>
reviewed_at: <timestamp>
command: /review1
reviewers: [functional, quality, performance, security, adr, data-side-effects]
reviewers_skipped: [<from reviewersSkipped, or empty>]
reviewer_warnings: [<"<source>: <warning>" for each reviewerWarnings entry, or empty>]
verify: { cap: <n>, unverified_beyond_cap: <n>, medium_cap: <n>, medium_unverified_beyond_cap: <n>, skeptic: "<verify.skeptic>" }
counts: { actionable: <n>, informational: <n>, downgraded: <n>, refuted: <n> }
risk: { pre: <n>, final: <n> }
posted: pending
---

# PR Review — <owner/repo> #<number>: <PR title>

Files reviewed (<n>):
- <each changed file>

## Summary

| Bucket | Count |
|---|---|
| Actionable (CRITICAL/HIGH, verified) | <n> |
| Actionable (CRITICAL/HIGH, unverified) | <n> |
| Informational MEDIUM (verified / unverified) | <n> / <n> |
| Informational LOW | <n> |
| Downgraded by verification | <n> |
| Refuted by verification | <n> |

<If reviewers_skipped is non-empty: one line naming them.>
<Each reviewer warning on its own line: `**Warning (<source>):** <warning>`.>

## Risk

Pre-review: <n>/5. Final: <n>/5.

<the final risk-score --md block, verbatim>

## Actionable Findings

### A1. CRITICAL — `<file>:<line>` — <source>
**Finding:** <full description, including the suggested fix as written by the reviewer>
**Verification:** VERIFIED — <full verification reason>
<or> **Verification:** UNVERIFIED — <"skeptic errored" | "beyond verify cap">

### A2. HIGH — ...

## Informational Findings

### I1. MEDIUM — `<file>:<line>` — <source>
**Finding:** <full description>
<For MEDIUM:> **Verification:** VERIFIED — <full verification reason> <or> UNVERIFIED — <"skeptic errored" | "beyond MEDIUM verify cap">
<If downgraded:> **Downgraded from <severity>:** <full downgradeReason>

## Refuted by Verification (not actionable — spot-check)

### R1. <original severity> — `<file>:<line>` — <source>
**Original finding:** <full description>
**Refutation:** <full refutation>

<If none: the single word "none".>

## Posting Record

Not posted.
```

Number findings A1…, I1…, R1… in the order displayed in Step 3, so the numbers in this file match the numbers in the terminal and in the Step 5 selection list.

After writing, print the absolute path on its own line.

**If `--no-post` was given, stop here.** Print: "Review written to <path>. Not posted (--no-post)."

---

## Step 4: Resolve Diff Positions

For each actionable and informational finding, resolve the correct line position in the PR diff:

```bash
gh api repos/{owner}/{repo}/pulls/{number}/files --jq '.[] | select(.filename == "PATH") | {filename, patch}'
```

For each finding:
- Locate the file in the PR diff
- Confirm the finding's line number appears in the diff hunks
- If the line is **not** in the diff, flag it for the fallback section in Step 6

Refuted findings are never resolved or posted.

---

## Step 5: Present Proposed Comments for Approval

**With `--auto-post`:** skip both questions below. Select the findings and the action by the **Auto-post** rules, print the selection in the format below with the chosen action, and go to Step 6.

Display actionable and informational findings using their Step 3 numbers (A1…, I1…), grouped by severity. Pre-select CRITICAL, HIGH, and MEDIUM findings with `[x]`; leave LOW unselected with `[ ]`. MEDIUM is pre-selected because, per the severity guide, it covers pattern inconsistencies, missing tests, and author questions — the comments a human reviewer would leave. MEDIUM findings are skeptic-verified like CRITICAL/HIGH; mark any that are UNVERIFIED (errored or beyond the MEDIUM cap) so the user can weigh that.

```
CRITICAL / HIGH (pre-selected, verified unless marked):
[x] A1 CRITICAL | src/main/java/Foo.java:42 | Null pointer dereference on unchecked input | functional
[x] A2 HIGH     | terraform/main.tf:15      | S3 bucket missing encryption configuration  | quality+security | UNVERIFIED (beyond cap)

MEDIUM (pre-selected, verified unless marked):
[x] I1 MEDIUM   | src/index.ts:1183         | Redundant .map() on input lines             | performance
[x] I2 MEDIUM   | src/model/User.java:12    | Status write lacks condition expression     | data-side-effects (downgraded from HIGH)

LOW (not selected — pick individually if desired):
[ ] I3 LOW      | src/index.ts:7            | Import line exceeds 200 chars               | quality
```

Below the list, show the final risk block from Step 2. It goes out in the review body with whatever comments the user accepts (Step 6), so the user sees it before it is posted.

Then use `AskUserQuestion` to select findings:
- Question: "Which comments would you like to post as a review on PR #<number>? (CRITICAL/HIGH/MEDIUM pre-selected)"
- Options:
  - "Post pre-selected" — post all CRITICAL, HIGH, and MEDIUM findings
  - "Post all" — post every finding including LOW
  - "Skip all" — post nothing, just keep the local report
  - "Let me pick" — user types comma-separated finding IDs (e.g. "A1,A3,I2") in the freeform/Other field

After the user selects findings, ask for the review action. **Default to "Comment" regardless of findings.** Findings come from agents and carry a false-positive rate even after verification; a comment states the evidence and leaves the developer room to fix or refute, whereas "Request changes" blocks merge and asserts certainty on the reviewer's behalf. Escalation is the human's call.

If any actionable finding is CRITICAL **and** `verified: true`, print one line before the question so the choice is informed: `Note: N verified CRITICAL finding(s) — consider "Request changes".` Do not change the default.

- Question: "What review action should this be? (Default: Comment)"
- Options:
  - "Comment" — neutral review, no approval or rejection (default)
  - "Approve" — approve the PR with comments
  - "Request changes" — request changes on the PR

---

## Step 6: Submit Review with Inline Comments

Build a JSON payload with all accepted findings and submit as a single atomic review:

```bash
gh api repos/{owner}/{repo}/pulls/{number}/reviews \
  --input - <<'JSON'
{
  "event": "<EVENT>",
  "body": "Code review: N comments across M files. Sources: functional, code-quality, performance, security, adr-compliance, data-side-effects reviewers; CRITICAL/HIGH/MEDIUM findings adversarially verified.",
  "comments": [
    {
      "path": "<file>",
      "line": <line>,
      "side": "RIGHT",
      "body": "**[SEVERITY] A1** Issue description\n\n**Suggested fix:** suggestion\n\n_A1 · Source: reviewer-name_"
    }
  ]
}
JSON
```

Every comment body carries the finding ID (`A1`, `I3`, …) twice — in the bold header and in the trailing source line — so the author can refer to it in a reply and so the Follow-up can map replies back to findings.

After the review posts, fetch the IDs GitHub assigned to each inline comment and pair them with finding IDs by path and line:

```bash
gh api repos/{owner}/{repo}/pulls/{number}/reviews/<review_id>/comments --jq '.[] | {id, path, line, body: .body[0:40]}'
```

Keep the `finding ID → comment ID` map; it goes into the Posting Record and drives reply matching in the Follow-up.

**Risk score in the body.** Append two newlines and the final `risk-score --md` block from Step 2, verbatim, to `body`, whatever the review action (Comment, Approve or Request changes). It goes out only with accepted comments: if the user chose "Skip all", post nothing, not even the block. If `risk-score` failed, post the body without it and don't mention it.

Where `<EVENT>` maps from the user's chosen verdict:
- "Comment" → `"COMMENT"`
- "Approve" → `"APPROVE"`
- "Request changes" → `"REQUEST_CHANGES"`

**Body-only review under `--auto-post`** (nothing selected): the body says what was reviewed ("Reviewed with /review1: six specialist reviewers (functional, code-quality, performance, security, ADR compliance, data side-effects), with CRITICAL/HIGH/MEDIUM findings adversarially verified."), then "No CRITICAL, HIGH or MEDIUM findings." (or, with a non-default `inline`, "No findings at the posted severities."), then one or two plain sentences specific to this PR on what the reviewers checked and passed that matters most. With `--out`, also write those sentences into the report as a final `## Clean-review note` section. Under `--auto-post`, every review body, with comments or without, then ends with "<n> LOW observations were noted locally and not posted. <n> findings were refuted on verification." before the risk block.

For a verified actionable or MEDIUM finding, append `_Verified: <verification reason>_` to the comment body. For a downgraded finding, append `_Downgraded from <severity>: <downgradeReason>_`.

**Only include findings whose lines resolved to the diff** (Step 4). For any findings flagged as outside the diff, post them as general PR comments:

```bash
gh pr comment <number> --body "**[SEVERITY] A4** \`file:line\`

<finding description>

**Suggested fix:** <suggestion>

_A4 · Source: reviewer-name_"
```

`gh pr comment` prints the comment URL; its trailing number is the comment ID. Record it in the same map.

---

**Label (optional):** only if the repo already has a `risk:N` label for the final score (`gh label list -R <owner/repo> --search risk:`), apply it with `gh pr edit <number> -R <owner/repo> --add-label risk:N --remove-label <any other risk:* label on the PR>`. Never create the label. If it is missing, say so in the summary as a suggested next step. Skip this when nothing was posted.

Print a summary: "Submitted review on PR #<number> with N inline comments (verdict: VERDICT, risk N/5). Posted M fallback comments. Skipped K findings. R findings refuted by verification (not posted)." Add the label result: applied `risk:N`, or "no risk:* labels in this repo".

**If `--out` was given**, update the report file to record what happened: replace `posted: pending` in the frontmatter with `posted: <COMMENT|APPROVE|REQUEST_CHANGES|skipped>`, and replace the `## Posting Record` body with the review URL (from the `gh api` response's `html_url`), the verdict, the review's `id`, the timestamp, and one line per posted finding in the form `A1 → inline comment <comment_id>` or `A4 → general comment <comment_id>`, followed by the list of skipped finding IDs. If the user chose "Skip all", record `posted: skipped` and "Not posted — user skipped." The comment IDs are what the Follow-up uses to find the author's replies.

---

## Follow-up: `/review1 <number> --update [<report-path>]` (alias: `/codeReviewUpdate <sha>`)

Run this section when invoked with `--update`, or when `/codeReviewUpdate` fires or the user says the author has pushed changes **after a `/review1` run in this session**. `/codeReviewUpdate` is a one-line prompt with no instructions of its own; this section is what it means after a review1 run. Do this instead of free-form re-reading. Do not re-run the full review from scratch, and do not skip the workflow.

**Where prior findings come from, in order of preference:** (1) the report file, if `--update <report-path>` names one or `--out` was used earlier in this session — read it, and take `head_sha`, the finding sections, and the Posting Record from there; (2) otherwise the earlier run's displayed findings and remembered head SHA in this conversation. If neither exists, say "No prior /review1 run found for PR #<number> in this session and no report path given" and stop — do not fall back to a fresh full review without being asked.

**If a report file will be rewritten** (from `--update <report-path>` or an earlier `--out`), run **Step 0** on that path before F1. The file exists, so the probe is the read-and-write-back form.

### F1. Compute the delta

```bash
git fetch origin
gh pr checkout <number>
git rev-parse HEAD                                        # new head SHA
git diff --name-only <reviewed_sha> HEAD                  # files changed since the review
git diff <reviewed_sha> HEAD > <scratch>/review1-PR<number>-followup.diff   # <scratch> as in Step 1
```

`<reviewed_sha>` is the head SHA recorded when the review ran (or the report's `head_sha`; after a previous follow-up, the last entry in `followups`). If a `<sha>` was given via `/codeReviewUpdate` and it is not the current head, say so and use HEAD. If no files changed, say "No changes since the review at <reviewed_sha>." and stop.

### F1.5. Fetch the author's replies (skip if nothing was posted)

If the original run posted to GitHub (Posting Record has comment IDs, or you posted in this session), fetch what the author has said since:

```bash
# Inline review comments, including replies; keep those newer than the review
gh api repos/{owner}/{repo}/pulls/{number}/comments --paginate \
  --jq '.[] | select(.created_at > "<reviewed_at>") | {id, in_reply_to_id, path, line, original_line, user: .user.login, created_at, body}'

# General PR comments newer than the review
gh api repos/{owner}/{repo}/issues/{number}/comments --paginate \
  --jq '.[] | select(.created_at > "<reviewed_at>") | {id, user: .user.login, created_at, body}'
```

Map each reply to a prior finding, in this order: (1) `in_reply_to_id` equals a comment ID in the Posting Record; (2) the body mentions a finding ID such as `A3` or `I2` (word-bounded); (3) same `path` and a `line`/`original_line` within a few lines of the finding. Drop replies you posted yourself as the reviewer (the review's own comments and your earlier threaded replies), but keep replies from any other account — when the PR is your own, the author and the reviewer are the same login and mapping by `in_reply_to_id` still works. A general comment that maps to no finding is shown in F4 under "Unmapped author comments" and passed to no agent.

Do not classify the replies yourself. Attach them raw; the Recheck agent classifies and verifies them against the code.

If nothing was posted (`--no-post`, or the user skipped posting), say "No posted comments, so no author replies to check." and skip this step.

### F2. Build `priorFindings`

Every **actionable** finding from the original run (A1…), plus any informational finding that was **posted** to the PR (from the Posting Record or your memory of Step 6). Each entry: `{ id: "A1", severity, file, line, description, authorReplies }`, using the original file:line and full description, with `authorReplies` as the list from F1.5 for that finding (`[{ author, at, body }]`, empty if none). Do not include refuted findings or unposted informational ones — the author was never asked to act on them.

### F3. Invoke the workflow in follow-up mode

Same workflow `name` (`review1-fanout`); `args`:
- `repoRoot`: as before
- `files`: **only** the changed files from F1
- `intent`: the original PR title and body, followed by: `Follow-up review after commit <new sha>. The prior findings listed below were reported to the author; check whether the changes address them and whether they introduced anything new.` — then the prior findings as a short list.
- `diffPath`: `<scratch>/review1-PR<number>-followup.diff` (resolved absolute path)
- `priorFindings`: the F2 list
- `skepticModel` / `skepticEffort`: same as the original run, if any were given

After the workflow returns, re-score the whole PR at the new head:

```bash
git fetch origin <baseRefName>
~/.claude/bin/risk-score -C <repo root> --base origin/<baseRefName> --pr <number> -R <owner/repo> --md
```

Don't pass `--fanout` here. The follow-up workflow reviewed only the files changed since the last review, so its `files` list would make every other file in the PR look unreviewed, and its findings miss the prior ones still open.

The workflow adds a **Recheck** phase (one agent per prior finding, cap 10) before the normal six-reviewer fan-out on the changed files. Each recheck returns `status` RESOLVED, OPEN, or WITHDRAWN with cited evidence, and `authorResponse` NONE, FIX_CLAIMED, REBUTTAL, DEFERRED, or QUESTION. A fix claim the code does not bear out stays OPEN; a rebuttal the code confirms becomes WITHDRAWN. New findings that land on a prior finding's file:line carry `matchesPrior: "<id>"`.

### F4. Display the reconciliation

```
## Follow-up: <reviewed_sha> → <new sha>  (<n> files changed)
Risk: <previous final>/5 → <new>/5  <top driver if it changed>

## Prior findings
A1  CRITICAL | .claude/bin/mutation-probe:48 | RESOLVED  | FIX_CLAIMED | <reason>
A2  HIGH     | src/Foo.java:112              | OPEN      | FIX_CLAIMED | <reason — what is still wrong, and why the reply does not hold>
A3  HIGH     | src/Baz.java:40               | WITHDRAWN | REBUTTAL    | <what the original finding got wrong>
A4  HIGH     | src/Qux.java:77               | OPEN      | DEFERRED    | <reason>  (author: "will address in PARTS-1234")
A5  HIGH     | src/Bar.java:29               | OPEN      | NONE        | beyond recheck cap (unchecked)

## Unmapped author comments
<any general comments since the review that mapped to no finding, quoted briefly — or "none">

## New findings (from the changed files)
A9   HIGH   | src/Foo.java:118 | <description> | functional | verified
I12  MEDIUM | ...

## Refuted by verification (new findings only)
none
```

Rules:
- For every prior finding with a REBUTTAL, print the author's reply beneath the row, then the agent's verdict on it. A rebuttal is the one place the author explicitly asked to be heard; the user should see both sides without opening the PR.
- WITHDRAWN findings are closed. Say so plainly and do not carry them into any later follow-up's `priorFindings`.
- Keep the original numbering for prior findings. Number new findings by continuing the original sequence (if the first run ended at A8 and I11, new ones start at A9 and I12), so numbers stay unique across the session.
- A new finding with `matchesPrior` is shown under the prior finding as "still flagged at the same site" rather than as a separate new item, unless its description is clearly a different defect.
- Prior findings marked `checked: false` are listed as OPEN with the reason shown; say plainly that they were not re-checked.

### F5. Report file and posting

- If the original run used `--out`, rewrite the same file: update `head_sha` and `reviewed_at` in the frontmatter, add `followups: [<new sha>]` (append on each follow-up), set `risk.final` to the new score and add a `**Follow-up <new sha>:** <n>/5` line with its block under `## Risk`, set each prior finding's section to include a `**Status (<new sha>):** RESOLVED|OPEN|WITHDRAWN — <reason>` line and, when the author replied, an `**Author response:** <FIX_CLAIMED|REBUTTAL|DEFERRED|QUESTION> — "<reply, quoted>"` line above it, and append the new findings under the existing A/I/R sections with their continued numbers. The file must still contain every finding ever raised on this PR.
- Then run Steps 4–6 on the **new** findings only, with the same defaults (CRITICAL/HIGH/MEDIUM pre-selected, action defaults to Comment), or with the **Auto-post** rules when `--auto-post` is given. Do not re-post prior findings. Under `--auto-post` the review is submitted even with no new findings, and its body starts with one line per prior finding (`<id> <severity>: RESOLVED|OPEN|WITHDRAWN — <author response, if any>`), then the count of new findings. The body carries the follow-up's re-scored block from F3 under the same rule as Step 6, and the label step re-runs with the new score.
- **Threaded replies on prior findings** are offered separately, after the new-findings selection, as a second `AskUserQuestion` with none pre-selected. Candidates: each WITHDRAWN finding (a short acknowledgement that the author was right, with the agent's reason), each OPEN finding whose author response was FIX_CLAIMED or REBUTTAL (the counter-evidence, cited), and each QUESTION (an answer drawn from the original finding and the code). Post accepted ones with `gh api repos/{owner}/{repo}/pulls/{number}/comments/<comment_id>/replies -f body=...` so they land in the existing thread, never as new inline comments. Skip this question entirely if no prior finding has an author response. **With `--auto-post`, don't ask and don't post any replies:** write each candidate to the report under `## Suggested thread replies (not posted)`, one per line as `- <finding id> → <comment id> (thread|issue): <reply text>` (`thread` for an inline review comment, `issue` for a general PR comment), or `none`. A human approves them later.
- If `--no-post` governed the original run, it governs the follow-up too: write the file and stop. `--auto-post` does not carry over: a follow-up uses it only if it is given again.

Print a summary: "Follow-up on PR #<number>: R resolved, O open, W withdrawn (B author rebuttals, F fix claims). N new findings (V verified). <posting summary or 'Not posted'>. <T threaded replies posted, or none>."
