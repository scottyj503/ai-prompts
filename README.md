# Claude Code Agents, Skills & Commands

A collection of specialized AI agents, expert skills, and workflow commands for Claude Code CLI to automate complex development workflows.

## Overview

This repository contains production-ready extensions that enhance Claude Code's capabilities for AWS serverless development, React micro-frontends, Java/Quarkus applications, infrastructure-as-code, technical design, gap analysis, and Jira story creation.

The extensions are organized into five categories:

- **Agents** — Autonomous subprocesses that scaffold projects, analyze codebases, and generate artifacts
- **Skills** — Expert consultants invoked inline for code review, architecture guidance, and troubleshooting
- **Commands** — Slash commands (`/command-name`) for common workflow tasks like fetching Jira issues, creating PRs, and reviewing code
- **Workflows** — JavaScript orchestration scripts run by Claude Code's Workflow tool for deterministic multi-agent fan-out (see [Workflow Scripts & Knowledge](#workflow-scripts--knowledge))
- **Knowledge** — Reference checklists that agents read at dispatch time

## Feature Analysis Pipeline

A 5-step pipeline that takes a Confluence spec page and turns it into Jira stories with full gap analysis:

```
/extract-critical-path → /extract-feature-designs → /feature-gap-analysis → /industry-standards-review → /create-jira-stories
```

**See [PIPELINE-GUIDE.md](PIPELINE-GUIDE.md) for the complete how-to**, including:
- Setting up the `repos/` directory with code checkouts
- Writing a `REPO_SUMMARY.md` (critical for accurate gap analysis)
- Running each step with parameters
- Reviewing outputs between steps
- Tips for better results

---

## Available Agents

### 1. **gap-analysis**
Performs multi-dimensional gap analysis across code repositories, schemas, scenarios, and UI designs.

**Use Cases:**
- Analyzing AWS serverless implementations (Lambda, DynamoDB, AppSync, React)
- Validating schema-to-code alignment
- Checking GAAP compliance for financial systems
- Validating TypeScript, React, GraphQL, and AWS Lambda best practices
- Identifying missing implementations and inconsistencies

**Triggers:** Automatically invoked when you request gap analysis, implementation validation, or compliance checking.

**Output:** Comprehensive gap report with prioritized findings and proposed story titles for user approval.

**Next Step:** Use `jira-story-creator` agent to convert approved findings to Jira.

---

### 2. **jira-story-creator**
Converts schema documentation and gap analysis findings into well-structured Jira epics and stories.

**Use Cases:**
- Creating Jira implementation tasks from JSON/GraphQL schemas
- Converting gap analysis findings to trackable work items
- Generating epics with dependency tracking
- Documenting foreign keys, transactions, and constraints

**Triggers:** Automatically invoked when you have approved schemas or gap findings to convert to Jira stories.

**Input:** Approved story list from gap-analysis agent OR direct schema files.

**Output:** Jira epics and stories with comprehensive descriptions, acceptance criteria, and "Blocks" relationships.

---

### 3. **schema-documentation**
Generates comprehensive, professional documentation for JSON schemas and workflow examples.

**Use Cases:**
- Creating schema overview documents with field references
- Documenting validation rules and state transitions
- Generating workflow examples with complete JSON data
- Creating API operation guides
- Optional Confluence upload

**Triggers:** Automatically invoked when you provide JSON schema files and request documentation.

**Output:** Well-structured markdown files with collapsible sections, code examples, and diagrams.

---

### 4. **react-mf-scaffolder**
Scaffolds new React Module Federation micro-frontend projects from scratch following bulletproof-react architecture.

**Use Cases:**
- Scaffolding new Module Federation micro-frontends
- Creating feature modules with GraphQL integration
- Implementing Zustand state management
- Setting up React Query for server state
- Configuring Playwright E2E and Vitest unit tests

**Triggers:** Automatically invoked when you request React Module Federation project scaffolding.

**Note:** For code review, architecture consultation, or working with existing code, use the `react-mf-expert` **skill** instead.

**Stack:**
- Module Federation with Vite
- GraphQL with codegen
- Zustand + React Query
- React Hook Form
- Playwright + Vitest

---

### 5. **java-quarkus-scaffolder**
Scaffolds new Java/Quarkus projects and components following best practices.

**Use Cases:**
- Creating new Quarkus REST API projects
- Generating service components with database integration
- Setting up Kafka messaging integration
- Implementing CRUD operations with security

**Triggers:** Automatically invoked when you request Quarkus project scaffolding.

**Note:** For code review, architecture consultation, or working with existing code, use the `java-quarkus-expert` **skill** instead.

**Stack:**
- Quarkus framework
- Gradle build system
- Spotless (Google Java Style Guide)
- JUnit 5, AssertJ, Mockito
- Security best practices (OWASP Top 10)

**External Rules:** Consults `~/.claude/java_rules.md` for comprehensive Java development guidelines.

---

### 6. **code-quality-reviewer**
Reviews code quality across multiple programming languages, ensuring adherence to best practices and linting rules.

**Use Cases:**
- Reviewing code after writing new features
- Validating refactored code
- Checking compliance with coding standards
- Identifying security vulnerabilities
- Verifying test coverage

**Triggers:** Automatically invoked after significant code changes or when you request code review.

**Output:** Structured report categorized by severity (Critical, High, Medium, Low) with actionable recommendations.

---

### 7. **adr-compliance-reviewer**
Analyzes repositories for compliance with accepted Architecture Decision Records (ADRs).

**Use Cases:**
- Verifying new services follow architectural guidelines
- Pre-release compliance checks
- Auditing ADR adherence across a codebase

**How it works:** Dynamically loads all accepted ADRs and their Implementation Guides from the `architecture-decisions` repository. Discovers ADRs via glob, loads corresponding ImplGuides, and builds a runtime compliance checklist — no hardcoded ADR list.

**Triggers:** Automatically invoked when you request ADR compliance analysis or before major releases.

**Output:** Detailed compliance report with specific `file:line` references, prohibited pattern traceability, and per-ADR scores.

---

### 8. **functional-reviewer**
Verifies that generated code functionally accomplishes what was requested.

**Use Cases:**
- Checking that implementations match requirements and acceptance criteria
- Verifying edge case and error path handling
- Validating integration points and API contracts
- Confirming completeness — no missing features or unfinished TODOs

**Triggers:** Dispatched by the routing-agent or `/review` command. Receives context via dispatch prompt.

**Output:** Requirements checklist with APPROVED/NEEDS_CHANGES verdict. Only CRITICAL issues block approval.

**Scope boundary:** Does NOT review style, formatting, performance, or security — those belong to other reviewers.

---

### 9. **performance-reviewer**
Reviews code for performance bottlenecks, inefficient algorithms, and optimization opportunities.

**Use Cases:**
- Identifying O(n^2) or worse algorithms in hot paths
- Detecting N+1 queries, missing pagination, queries in loops
- Flagging unbounded collections, missing resource cleanup, blocking I/O
- Language-specific patterns (Java Stream misuse, React re-renders, Terraform serial dependencies)

**Triggers:** Dispatched by the routing-agent or `/review` command.

**Output:** Prioritized findings with PASS/FAIL verdict. Includes scalability concerns for 10x/100x growth.

---

### 10. **lambda-performance-reviewer**
Specialized performance reviewer for Java Quarkus applications running in AWS Lambda.

**Use Cases:**
- Cold start optimization (init phase weight, extension audit, native image readiness, SnapStart)
- SnapStart checkpoint priming audit (prime-path targets the hot endpoint, permanent seed data, startup ordering, fail-closed redaction, priming outcome probes)
- Post-restore connection lifecycle (CRaC hooks, weak-reference retention pitfalls, pool TTL tuning, safe connect-retry patterns)
- Honest error semantics under throttling (DynamoDB transactWriteItems cancellation-reason inspection → retryable 503, not 400/409/500)
- DynamoDB access patterns (sparse GSI vs partition scan+filter, tombstone read-amplification)
- Memory right-sizing based on live CloudWatch metrics
- SDK usage audit (v1 vs v2, connection reuse, async clients)
- X-Ray instrumentation assessment (infra + application + downstream coverage)
- Live observability via CloudWatch metrics, Logs Insights (incl. first-invoke-after-restore percentile splits), and X-Ray traces

**Triggers:** Dispatched when reviewing Lambda-deployed Java services. Accepts optional SSO profile and Lambda ARN for live data.

**Output:** Detailed report with cold start assessment, runtime performance section (when live data available), infrastructure recommendations, and PASS/FAIL verdict.

---

### 11. **node-lambda-performance-reviewer**
Specialized performance reviewer for Node.js/TypeScript Lambda functions (AppSync resolvers, BFFs, event consumers). Distilled from the M10 load-test remediation (PARTS-1455): on Node Lambdas, cold-start cost is dominated by bytes of JavaScript parsed at init, so bundle composition is the highest-leverage review target.

**Use Cases:**
- Bundle composition audit (barrel imports vs subpath imports of exports-map libraries, esbuild metafile analysis, accidental heavyweight payloads, `moduleResolution: bundler` correctness)
- Auth-token lifecycle under concurrency (singleton helpers, init-time prefetch, expiry buffer, SigV4 nonce/signature-replay 401s)
- Observability tax (ADOT layer parse cost vs instrumentation activation, in-process lite-SDK tracing, bootstrap import ordering, flush-on-return/throw, presigned-URL credential-leak checks)
- Self-enforcing guardrails (ESLint barrel bans, packaging/build-output contract tests, calibrated cold-start budget tests)
- Live init-duration verification via Logs Insights with day-binned before/after deploy comparison

**Triggers:** Dispatched when reviewing Lambda-deployed Node/TypeScript services. Accepts optional SSO profile and function name for live data.

**Output:** Bundle assessment with size budgets, auth/observability findings, runtime init-duration stats (when live data available), and PASS/FAIL verdict.

---

### 12. **security-reviewer**
Reviews code for security vulnerabilities, OWASP Top 10 issues, and security best practices.

**Use Cases:**
- OWASP Top 10 analysis (injection, broken auth, XSS, IDOR, etc.)
- Input validation and sanitization at external boundaries
- Cryptography audit (weak algorithms, hardcoded keys, missing encryption)
- Language-specific patterns (Java endpoint auth, React XSS, Terraform IAM/S3/SG)
- Grep-based anti-pattern scanning (eval, shell=True, innerHTML, 0.0.0.0/0, etc.)

**Triggers:** Dispatched by the routing-agent or `/review` command.

**Output:** Prioritized findings with OWASP/CWE references, attack scenarios, and PASS/FAIL verdict.

---

### 13. **tech-design**
Creates comprehensive technical design documentation for AWS serverless applications following a Technical Review Checklist.

**Use Cases:**
- Planning new AWS serverless features before development
- Documenting existing architecture for knowledge transfer
- Generating architecture diagrams (Mermaid/PlantUML/ASCII)
- Documenting data models (DynamoDB), API contracts, security flows, and capacity planning
- Validating design completeness against a checklist

**Triggers:** Automatically invoked when planning new features or documenting existing systems.

**Output:** Markdown design document ready for technical review. Can feed into `gap-analysis` agent.

---

### 14. **qa-testing-agent**
Guides testers through the complete QA lifecycle — from story intake through test execution, results formatting, and Jira posting.

**Use Cases:**
- Generating test plans from Jira story acceptance criteria
- Selecting mobile device test matrices
- Formatting test results for Jira comments
- Posting QA results to Jira issues
- Translation testing verification

**Triggers:** Automatically invoked when you request QA testing guidance, test plan creation, or test results formatting.

**Output:** Structured test plans, formatted test results, and Jira comments.

---

### 15. **routing-agent**
SDLC orchestration agent that coordinates the complete software development lifecycle — planning, implementation, review, and delivery.

**Use Cases:**
- Building complete software projects that require multi-phase coordination
- Dispatching work to language-specific subagents (Python, TypeScript, Java/Quarkus, Terraform, Go, React)
- Orchestrating functional and code quality reviews with retry loops
- Handling git commits and PR creation

**Triggers:** Automatically invoked when building complete software projects that require planning, implementation, review, and delivery.

**Subagents:** python-agent, typescript-agent, java-quarkus-agent, terraform-agent, golang-agent, react-agent, functional-reviewer, code-quality-reviewer, performance-reviewer, security-reviewer, adr-compliance-reviewer.

---

### 16. **bug-bash-runner**
Two-phase agent for batched bug triage and fixing. Drives verification in MCP (Playwright or Chrome DevTools), pauses for human direction, then runs per-ticket TDD with runtime green-check.

**Use Cases:**
- Triaging a Jira bug-bash umbrella with multiple child tickets
- Verifying a batch of bug keys against a running app (reproduce or close out)
- Driving the per-ticket TDD loop with worktree-per-ticket and PR-per-ticket
- Posting PR announcements to the project's Slack channel
- Tracking already-fixed bugs and closing them with a previewed Jira comment + transition

**Triggers:** Automatically invoked when you reference a bug-bash umbrella, paste a list of bug keys, or use phrases like "bug bash", "let's go through these bugs", or "verify and fix these". Also invoked by the `/bug-bash` command.

**Phases:**
- Phase 1 (verify) — fan-out subagents per ticket, no Jira mutations, ends in `AskUserQuestion` checkpoint
- Phase 2 (fix) — per-ticket TDD with subagent fan-out for research/red/green; runtime green-check in MCP; project verification bundle; PR + Slack post

**Output:** Single bug-bash report file with verdicts + fix directions, then (if approved) PRs per ticket with consistent branch naming.

**Memory-driven:** Reads project-specific knobs (Jira field/transition IDs, Slack channel, dev-server port, verification bundle) from auto-memory rather than hardcoding — portable across projects.

**Cross-reference:** Use the `/bug-bash` command to kick off in triage-only mode with explicit ticket-key arguments.

---

### 17. **terraform-agent**
Generates Terraform infrastructure as code following AWS best practices with proper state management, security, and testing.

**Use Cases:**
- Creating new Terraform project scaffolding for AWS deployments
- Generating infrastructure modules and resources
- Setting up state management, security scanning, and linting

**Triggers:** Automatically invoked when you request Terraform infrastructure generation.

**Stack:**
- Terraform (latest stable)
- AWS provider
- tflint, checkov/tfsec
- terraform-docs
- terratest

**External Rules:** Consults `~/.claude/terraform_rules.md` for comprehensive Terraform development guidelines.

---

### 18. **release-readiness-reviewer**
Read-only analyst that, given a set of Jira ticket keys, determines exactly what it takes to move them to all environments — which repos, whether each is already live in prod, the Terraform/HCL footprint, and what *else* rides along when shipping `master` HEAD. Returns a verified deploy plan and stops; triggers nothing.

**Use Cases:**
- "What needs to deploy to get PARTS-XXXX to all envs?"
- Deciding pending-vs-already-live by comparing the deployed prod SHA to a ticket's PR merge commits
- Detecting the "shipping master HEAD drags in other tickets" bundle, and real Terraform vs `sherpa.yml` infra changes

**Triggers:** Automatically invoked for ticket-keyed release-readiness / deploy-state / "is this in prod yet" questions. Also the analysis phase of the `/ready-for-launch` command.

**Output:** A deploy-plan report — per-ticket verdict, per-repo mechanism + master/prod SHAs, bundle warnings, Terraform steps, and a recommended sequence.

**Cross-reference:** `/ready-for-launch` executes this plan with human approval gates. Distinct from `deployment-pipeline-orchestrator` (Port.io, single-stack, auto-approve).

---

### 19. **data-side-effects-reviewer**
Reviews changes for blast radius on already-persisted or already-migrated data. Adopted from [srhoton/dotfiles PR #53](https://github.com/srhoton/dotfiles/pull/53).

**Use Cases:**
- Hash / sourceHash / checksum / idempotency-key / dedup-key / ID-derivation changes that would re-key or re-flag existing records
- Unguarded status or flag overwrites (no condition expression, no read-compare)
- Schema or version bumps whose companion artifacts (JSON schema files, fixtures, contracts) were not updated in the same change
- Re-run and backfill safety of migration and transform code

**Triggers:** Dispatched by the `/review1` workflow. Returns zero findings when the change touches no persistence, identity, status, or schema surface.

**Output:** Findings describing what changes for existing data, the blast radius, and how to fix it. PASS/FAIL verdict when run standalone.

---

## Available Skills

Skills are expert consultants that run inline (not as subagents). They provide guidance, review, and troubleshooting without generating full project scaffolds.

### 1. **java-quarkus-expert**
Expert consultant for Java/Quarkus application development with Gradle.

**Use For:** Code review, architectural guidance, implementation consulting, pattern validation, troubleshooting, testing strategy, and security review.

**Scaffolding?** Use the `java-quarkus-scaffolder` agent instead.

---

### 2. **react-mf-expert**
Expert consultant for React Module Federation micro-frontends using bulletproof-react architecture patterns.

**Use For:** Code review, architectural guidance, implementation consulting, pattern validation, troubleshooting Module Federation/GraphQL/state management, and ESLint/config review.

**Scaffolding?** Use the `react-mf-scaffolder` agent instead.

---

### 3. **react-testing-expert**
Expert consultant for comprehensive React testing strategies.

**Use For:** Testing strategy, mocking patterns, test data generation with Faker.js, coverage guidance, and debugging failing tests.

**Covers:** Unit tests (Vitest), integration tests (React Testing Library), E2E tests (Playwright), and API tests (GraphQL).

---

## Available Commands

Commands are slash commands invoked as `/command-name` (or `/command-name <arguments>`) for common workflow tasks.

| Command | Description |
|---------|-------------|
| `/catchup` | Git diff this branch against main/master to build context |
| `/catchUpAndGetJira <issue-key>` | Build branch context via git diff + fetch Jira issue details |
| `/get-jira <issue-key>` | Fetch Jira issue details (summary, description, status, priority) |
| `/getConfluencePage <page-id\|url\|title>` | Fetch and render a Confluence page as markdown (optional `--prompt` for analysis) |
| `/getPRComments <pr-number>` | Fetch GitHub PR comments and analyze codebase in context (optional `--author` filter) |
| `/review <pr-number>` | Run four parallel reviewers (functional, quality, performance, security) on a PR via hand-dispatched Agent calls and submit a GitHub review with inline comments |
| `/review1 <pr-number> [--out <path>] [--no-post \| --auto-post]`<br>`/review1 --update [<pr-number>] [<report-path>] [--auto-post]` | Run six reviewers (the four above + ADR + data-side-effects) via the `review1-fanout` Workflow script, adversarially verify each CRITICAL/HIGH/MEDIUM finding with a skeptic agent, then submit a GitHub review. Each run also scores the PR's risk 1-5 with `bin/risk-score`, before and after the reviewers (information only; the final block goes in the review body; see `bin/` below). `--out` writes the full review (frontmatter + every finding, verification, and refutation) to a markdown file; `--no-post` stops there without touching GitHub, for reviewing your own PRs into a file another process consumes. `--auto-post [block_on=..] [inline=..] [otherwise=APPROVE|COMMENT]` applies a posting policy instead of asking (defaults: COMMENT on any CRITICAL/HIGH, post CRITICAL/HIGH/MEDIUM inline, else APPROVE), always posts exactly one review, holds if the head moved, and writes thread replies to the report instead of posting them; for headless runs, which should also pass `--disallowedTools AskUserQuestion`. Requires the Workflow tool; falls back to telling you to run `/review` |
| `/codereview <pr-number>` | Pull down a PR and run the code-quality-reviewer agent on it |
| `/codeReviewUpdate <commit-sha>` | Re-review after changes have been made to a PR |
| `/create-pr` | Add, commit, push, and create a pull request via GitHub CLI |
| `/reviewitadr` | Run the adr-compliance-reviewer agent on the current repository |
| `/java-branch-refactor` | Analyze the git diff for this branch and identify refactoring opportunities (Java/Quarkus) |
| `/mergeandresolve` | Merge master and resolve conflicts, then verify build/lint/tests pass |
| `/extract-critical-path <page-id>` | Extract features, ACs, and Figma links from a Confluence spec page (Pipeline Step 1) |
| `/extract-feature-designs` | Extract Figma design specs per feature from Step 1 output (Pipeline Step 2) |
| `/feature-gap-analysis --feature-code=CODE` | Compare features + designs against repo code to identify gaps (Pipeline Step 3) |
| `/industry-standards-review` | Compare gap report against industry standards and best practices (Pipeline Step 4) |
| `/create-jira-stories --initiative=KEY` | Create Jira epic, stories, subtasks, and dependency links from gap report (Pipeline Step 5) |
| `/post-jira-comment <issue-key>` | Post a comment to a Jira issue via REST API |
| `/qa-test-plan` | Generate a QA test plan from story context, branch diff, and PR changes |
| `/createReview [--omit=N,...] [--approve]` | Post a GitHub PR review with inline comments from a prior `/codereview` run |
| `/figma-extract <figma-url>` | Extract Figma design specs (frames, components, tokens) for offline analysis |
| `/getLatestClaudeReleaseNotes [version]` | Fetch the latest Claude Code release notes from GitHub |
| `/bug-bash <TICKET-KEY> [TICKET-KEY ...]` | Kick off a bug-bash verification run on a list of Jira tickets (or a single umbrella key) using the bug-bash-runner agent |
| `/ready-for-launch <TICKET-KEY> [TICKET-KEY ...]` | Move a set of Jira tickets to all envs (QA→STAGE→PROD→DEMO) via Harness — analyze with release-readiness-reviewer, confirm, promote/deploy + Terraform with human gates, then comment + close + announce in #parts_qa |
| `/trueup-all [context ...] [--no-verify]` | True-up every Fullbay bounded context under `~/code/fb/<context>/architecture/` (or only the named ones) via the `trueup-all` Workflow: one agent per context follows that directory's CLAUDE.md procedure, an independent verifier re-runs its completeness checks, one repair round fixes what it finds, and anything still open is carried forward to the next run. Writes `fb/trueup-reports/<date>.md` |

---

## Workflow Scripts & Knowledge

Three directories support `/review1` and `/trueup-all` and are intended to grow.

### `workflows/`

Plain JavaScript scripts executed by Claude Code's built-in **Workflow** tool. They are not Node modules: the tool injects `agent()`, `parallel()`, `pipeline()`, `phase()`, `log()`, `args`, and `budget` as globals, and runs the body inside an async function. Load the `workflow-authoring` skill (`/workflow-authoring`) before editing one; the API is specific enough that mistakes surface as silent `null` results rather than errors.

| Script | Purpose |
|--------|---------|
| `review1-fanout.js` | Six specialist reviewers in parallel with schema-validated findings, dedup by `file:line` with source merging, then one skeptic agent per CRITICAL/HIGH finding (cap 10) and per MEDIUM finding (separate cap 10) returning `CONFIRMED`, `REFUTED`, or `DOWNGRADE`. Returns `{ actionable, informational, refuted, reviewersSkipped, reviewerWarnings, verify, recheck, files }`; `files` is the reviewed list, which `bin/risk-score --fanout` compares with the diff. |
| `trueup-all.js` | One agent per bounded context runs the true-up procedure from `~/code/fb/<context>/architecture/CLAUDE.md` (pull reference clones, check GitHub drift, document new contracts in `ARCHITECTURE.md`), then an independent verifier re-runs that CLAUDE.md's completeness checks; a failed verification gets one repair agent and one re-verify, and anything still open is carried forward to the next run rather than failed (the command runs daily). Returns `{ date, fbRoot, summary, results }`. Invoked by `/trueup-all`. |

`review1-fanout.js` args (passed by `/review1` as a JSON object):

| Arg | Required | Meaning |
|-----|----------|---------|
| `repoRoot` | yes | Absolute path of the checked-out repo |
| `files` | yes | Changed-file paths relative to `repoRoot`; the reviewers' entire scope |
| `intent` | yes | PR title + body, treated as the user's requirements |
| `diffPath` | no | Absolute path to a file holding `gh pr diff` output; reviewers read it first. A path, not the text — large content must never travel through tool-call args, or the orchestrating model substitutes a placeholder |
| `skepticModel` | no | Model for Verify-phase skeptics and Recheck agents. Defaults to Opus regardless of the session model; pass only to experiment deliberately |
| `skepticEffort` | no | Reasoning effort for skeptics (`low` … `max`). Omit to inherit |
| `scopeNote` | no | Replaces the default scope-bounds paragraph |
| `priorFindings` | no | Follow-up mode. Findings from an earlier run on the same PR as `[{ id, severity, file, line, description }]`. Adds a **Recheck** phase (one agent per prior finding, cap 10) returning RESOLVED or OPEN with current-code evidence; `files` should be only the files changed since that run. Result gains a `recheck` array and new findings on a prior file:line carry `matchesPrior` |

`trueup-all.js` args (passed by `/trueup-all` as a JSON object):

| Arg | Required | Meaning |
|-----|----------|---------|
| `fbRoot` | yes | Absolute path of the `fb` directory |
| `date` | yes | Today as `YYYY-MM-DD`; workflow scripts cannot read the clock |
| `contexts` | yes | `[{ name, dir }]` — folder name under `fb/` and absolute `architecture/` path. The command discovers these from `fb/*/architecture/CLAUDE.md` and applies any names given as arguments |
| `verify` | no | `false` skips the Verify and Repair phases (`/trueup-all --no-verify`) |
| `model` | no | Model for every subagent. Defaults to `sonnet` and is pinned, so the session model does not leak in |
| `models` | no | Per-phase override of `model`: `{ trueup?, verify?, repair? }`. `/trueup-all --opus-trueup` passes `{ trueup: "opus" }` |
| `carryForward` | no | `{ "<context>": ["<item>", …] }` — open items from the previous report's `## Open items` section; the true-up agent checks them first and resolves or re-reports each |

Design notes, decided when porting from srhoton/dotfiles PR #53:
- Reviewers take their model from agent frontmatter (Opus, Sonnet for ADR). Skeptics and Recheck agents are pinned to Opus in the script, since they make the judgment call; `skepticModel` overrides that only on purpose. (Originally they inherited the session model; changed 2026-10-27 to match srhoton/dotfiles.)
- One skeptic per finding, not a majority vote. Its job is to stop one over-reporting reviewer from driving bad fixes; the human selection step in `/review1` is the second vote.
- A `DOWNGRADE` verdict moves a real-but-minor finding to informational rather than discarding it. Refuted findings are always displayed for spot-checking, never posted.
- No per-agent verdict: judgment is per-finding. The review action defaults to "Comment" regardless of findings, so the developer can fix or refute; a verified CRITICAL prints a nudge toward "Request changes" but does not change the default.
- CRITICAL, HIGH, and MEDIUM findings are pre-selected for posting; LOW is opt-in. MEDIUM is not skeptic-verified and is labeled as such in the selection list.
- When CRITICAL/HIGH findings exceed the cap, the ones verified first are those more reviewers agreed on.
- The risk score (added 2026-12-08, ported from srhoton/dotfiles PR #97) is information only. It never changes which reviewers run, which findings are pre-selected, or the "Comment" default, and it goes in the terminal and the report file. It also goes in the GitHub review body with the accepted comments (never on its own), and a `risk:N` label is applied if the repo already has those labels; never created. This matches srhoton/dotfiles `/reviewit`.

### `bin/`

Deterministic helper scripts that commands run in the main loop: no model, so they cost nothing and give the same answer for the same input. `/review1` calls them as `~/.claude/bin/<name>`, so the directory is linked as a whole (see Installation). The risk-score set below is copied from srhoton/dotfiles `.claude/bin/`; Python 3 standard library only.

| Script | Purpose |
|--------|---------|
| `risk-score` | A 1-5 risk rating for a change, from four dimensions scored 1-5: **hot** (fan-in, 90-day churn, entry points, shared libs, and prod Lambda traffic with `--live`), **complexity** (lines changed, file/dir spread, branch tokens added, nesting depth), **config** (Terraform, app config, env vars, dependency manifests, schemas) and **review gap** (test ratio, untested files, diff size; with `--fanout` skipped reviewers, open findings, refuted ratio and diff files outside the reviewed list; with `--pr` unresolved threads, approvals and a moved PR head). Score = max(weighted mean, highest dim - 1); a dim it cannot compute counts as 3, so missing data never lowers the score. `--md` prints the block `/review1` shows; `--help` documents every flag. |
| `pr-context` | Reads a PR's state through `gh` (threads, reviews, checks, diff). `risk-score --pr` uses its `--json` output. |
| `aws-target` | Resolves and checks the AWS profile for an env (`eval "$(aws-target prod)"`). `risk-score --live` uses it for its read-only prod CloudWatch query. |
| `lib/*.py` | Shared modules: `diff_scope` (base resolution, diff reading), `fanout_result` (reads a workflow result file), `numbered_diff`, `pr_feedback`. |

Tests: `bash bin/tests/<script>.sh` (`risk-score`, `pr-context`, `aws-target`). They use stub `git`/`gh`/`aws` commands and touch no network. Three upstream cross-checks against files not ported here (`review-fanout.js`, `review-signals`, `pr-review-post`) are re-pointed at `review1-fanout.js` or skipped. The `slice-*` scripts in `bin/` are unrelated to `/review1`.

### `knowledge/`

Reference files agents read at dispatch time.

| File | Purpose |
|------|---------|
| `conventions.md` | Team conventions that look like inconsistencies from the code alone, with the severity each should receive. All six reviewers read it before rating. Sourced from the canonical `prt-parts-svc/.claude/rules/` guides. Entries: **QAC/Xray test tags** — placeholders (`QAC-XXXX`, `QAC-TBD`) are LOW because developer PRs ship them and QA fills in the real ID; attaching a real ID to a different test (the guide forbids reuse), or stripping existing references, is MEDIUM; a scenario that merely moved files and kept its number is not flagged; real IDs are never flagged. **Piton environment tags** — a `@Tag("prod")` test that performs any write is HIGH, since `prod` executes against real production. Append a section whenever a review round flags an intentional convention. |
| `defect-classes.md` | Red-team checklist of eight defect classes that fix rounds tend to introduce (fail-open defaults, unconditioned overwrites, serializer allow-list drops, stale literals, vacuous assertions, lockfile/package-manager mismatches, unverified-404 deletion, warn-log amplification). The functional and data-side-effects reviewers check every diff against it. Each entry's **History** line is a placeholder: record the first Fullbay incident that confirms the class, and append new classes when a review round confirms one. |

---

## Installation

### Project-Level (Recommended for Teams)

Copy the directories to your project's `.claude/` directory:

```bash
mkdir -p .claude/agents .claude/commands .claude/skills
cp agents/*.md .claude/agents/
cp commands/*.md .claude/commands/
cp skills/*.md .claude/skills/
```

### User-Level (Available Across All Projects)

Copy to your home directory:

```bash
mkdir -p ~/.claude/agents ~/.claude/commands ~/.claude/skills
cp agents/*.md ~/.claude/agents/
cp commands/*.md ~/.claude/commands/
cp skills/*.md ~/.claude/skills/
```

### Symlinks with `install.sh` (Recommended for a Single Machine)

Symlinking keeps `~/.claude` in sync with this repo without re-copying. `install.sh` makes the links and registers the hooks:

```bash
./install.sh --check     # report what is missing; exits 1 if anything would change
./install.sh --dry-run   # print what it would do
./install.sh             # do it
./install.sh --no-hooks  # links only; leave ~/.claude/settings.json alone
```

| Source | Linked to | Why |
|--------|-----------|-----|
| `agents/*.md`, `commands/*.md` | `~/.claude/agents/<file>`, `~/.claude/commands/<file>` | One link per file |
| `skills/<name>.md` | `~/.claude/skills/<name>/SKILL.md` | Claude Code expects one folder per skill |
| `workflows/`, `knowledge/`, `bin/` | `~/.claude/<dir>` | Whole directories: `/review1` uses `~/.claude/workflows/...` and `~/.claude/bin/...`, and track `CLAUDE.md` files import `~/.claude/knowledge/slice-process.md` |
| `bin/slice-*` | `~/.local/bin/<name>` | The slice commands call `slice-msg`, `slice-snap` and `slice-mutate` by name, so they must be on `PATH` |
| `hooks/hooks.json` | `hooks` in `~/.claude/settings.json` | Each listed hook is added as a command, with the event and matcher given there |
| `shell/claude-tmpdir.zsh` | Not linked: you source it from `~/.zshrc` | The installer only checks for it, and for `.claude-tmp/` in your global git ignore file; see [Claude Code temp files](#claude-code-temp-files-in-the-project) |

- **Safe to re-run:** links that are already right are left alone.
- **It never replaces a real file, or a link that points somewhere else.** It reports those as warnings and moves on.
- **`install.exclude`** lists repo files to leave unlinked on purpose.
- **`settings.json` is merged, not rewritten,** and backed up to `settings.json.bak-<time>` before any change. A hook is matched by its script name: a changed matcher is updated, and other hooks are kept.
- **To add a hook,** put the script in `hooks/`, list it in `hooks/hooks.json`, and re-run the installer.
- Works with macOS `/bin/bash` 3.2; the settings merge needs `python3`.

### Claude Code temp files in the project

Claude Code keeps each session's scratchpad, sockets and other temp files in the system temp folder: `/tmp`, which on macOS is `/private/tmp`, so they show up as `/private/tmp/claude-<uid>/...`. `shell/claude-tmpdir.zsh` wraps `claude` in a zsh function that sets `CLAUDE_CODE_TMPDIR` to `./.claude-tmp` of the folder you start it in.

```bash
# ~/.zshrc
source "$HOME/code/scottyj503/ai/shell/claude-tmpdir.zsh"

# global git ignore (git config --global core.excludesFile, or ~/.config/git/ignore)
.claude-tmp/
```

- **Aliases go through it.** An alias such as `alias cl="claude --model ..."` expands to `claude`, which is now the function, so it needs no change. Shell functions that call `claude` do too.
- **An explicit `CLAUDE_CODE_TMPDIR` wins.** The wrapper only sets it when it is not already set.
- **It is not cleaned up.** A reboot clears `/private/tmp`, but nothing clears `.claude-tmp/`; delete old ones when you like.
- **Only your interactive shell uses it.** The IDE extensions, the desktop app and scripts that don't load `~/.zshrc` still use `/tmp`.
- **`/insights` is not affected.** It reads session history in `~/.claude/projects/` and keeps its data in `~/.claude/usage-data/`.
- `hooks/guard-tmp-writes.sh` blocks writes to bare `/tmp` either way and never blocks `.claude-tmp/`.

The copy-based installs above skip `bin/`, so `/review1` there prints that `risk-score` is missing and carries on without a score. To get it, copy or link `bin/` to `~/.claude/bin`.

Note: Claude Code loads agents, commands and hooks at session start, so restart after installing. Until then a newly linked agent isn't available to the Workflow tool; `review1-fanout.js` logs it under `reviewersSkipped` rather than failing.

## Usage

### Automatic Invocation (Recommended)

Simply describe what you want to accomplish, and Claude will automatically invoke the appropriate agent or skill:

```bash
# Triggers gap-analysis agent
"Analyze gaps in my AWS Lambda implementation"

# Triggers jira-story-creator agent
"Create Jira stories from these approved gaps"

# Triggers react-mf-scaffolder agent
"Scaffold a new Module Federation project for user profiles"

# Triggers java-quarkus-scaffolder agent
"Generate a Quarkus REST API for order management"

# Triggers schema-documentation agent
"Generate documentation for this JSON schema"

# Triggers code-quality-reviewer agent
"Review the code quality of my recent changes"

# Triggers tech-design agent
"Create a technical design document for the new notifications feature"

# Triggers security-reviewer agent
"Check this code for security vulnerabilities"

# Triggers adr-compliance-reviewer agent
"Check this repo for ADR compliance"

# Triggers qa-testing-agent
"Help me test PROJ-456"

# Triggers terraform-agent
"Generate Terraform for an S3 bucket with CloudFront"
```

### Slash Commands

```bash
/get-jira PROJ-123
/catchup
/review 42
/codereview 42
/create-pr
/reviewitadr
/getConfluencePage 12345678 --prompt="summarize the critical path"
```

### Skills (Inline Expert Consultation)

```bash
# Triggers java-quarkus-expert skill
"Review this Quarkus service for best practices"

# Triggers react-mf-expert skill
"Should I use Zustand or React Query for this state?"

# Triggers react-testing-expert skill
"Help me write Playwright tests for the login flow"
```

## Agent Architecture

All agents follow Claude Code best practices:

### YAML Frontmatter Structure
```yaml
---
name: agent-name
description: |
  PROACTIVELY use this agent when... MUST BE USED when...
  [Detailed description with trigger scenarios]
tools: Read, Write, Edit, Bash, Glob, Grep, AskUserQuestion, TodoWrite
model: sonnet
---
```

### Key Design Principles
- **Proactive triggers** for automatic invocation
- **Explicit tool restrictions** for security
- **Clear activation scenarios** in descriptions
- **Cross-references** between related agents and skills
- **Focused, single-responsibility** design
- **Agent/Skill separation**: Agents scaffold, Skills consult

## Workflows

### Complete Gap-to-Jira Workflow

1. **Gap Analysis Phase**
   ```
   User: "Analyze gaps between my schemas and Lambda implementations"
   -> gap-analysis agent analyzes code, schemas, scenarios
   -> Presents findings and proposed stories
   -> User approves/revises story list
   ```

2. **Jira Creation Phase**
   ```
   User: "Create Jira stories from approved gaps"
   -> jira-story-creator agent creates epics and stories
   -> Links dependencies with "Blocks" relationships
   -> Documents constraints and acceptance criteria
   ```

### Direct Schema-to-Jira (Skip Gap Analysis)

```
User: "Create Jira stories from api-schema.json"
-> jira-story-creator agent reads schema directly
-> Generates implementation stories
-> No gap analysis needed
```

### Tech Design to Gap Analysis

```
User: "Create a technical design for the new billing feature"
-> tech-design agent interviews, scans code, generates design doc
-> User approves design
User: "Now analyze gaps against the design"
-> gap-analysis agent uses design doc as input
```

### Full PR Review Pipeline

```
/review 42
  -> Checks out PR, fetches diff
  -> Dispatches 4 reviewers in parallel via Agent calls:
     functional-reviewer, code-quality-reviewer,
     performance-reviewer, security-reviewer
  -> Aggregates and deduplicates findings
  -> Presents severity-grouped checklist for user approval
  -> Submits atomic GitHub review with inline comments
```

### Verified PR Review Pipeline (Workflow)

```
/review1 42
  -> Checks out PR, fetches diff, records repo root
  -> Invokes Workflow by name: review1-fanout  (resolved from ~/.claude/workflows/)
       Review phase (parallel, schema-validated findings):
         functional-reviewer, code-quality-reviewer, performance-reviewer,
         security-reviewer, adr-compliance-reviewer, data-side-effects-reviewer
         (functional + data-side-effects also check ~/.claude/knowledge/defect-classes.md)
       Dedup by file:line, merge sources, keep highest severity
       Verify phase: one skeptic per CRITICAL/HIGH finding (cap 10)
         -> CONFIRMED (actionable) | REFUTED (shown, never posted) | DOWNGRADE (informational)
  -> Displays actionable / informational / refuted sections
  -> [--out <path>]  Writes the full report (YAML frontmatter + A1…/I1…/R1… findings)
  -> [--no-post]     Stops here — file only, nothing posted
  -> Presents checklist (CRITICAL/HIGH/MEDIUM pre-selected); review action defaults to Comment
  -> Submits atomic GitHub review with inline comments; updates the report's Posting Record
```

Own-PR pattern: `/review1 42 --out ~/reviews/ --no-post` writes `~/reviews/review-PR42.md`, which a later session or worktree process can read and act on. Finding numbers in the file match the terminal display and the Step 5 selection list.

Follow-up pattern: after the author pushes, `/review1 --update` (or its alias `/codeReviewUpdate <sha>` in the same session) runs review1's Follow-up section — it diffs from the reviewed SHA, re-invokes the workflow on only the changed files with the prior actionable findings as `priorFindings`, shows each as RESOLVED, OPEN, or WITHDRAWN with evidence, numbers new findings by continuing the original sequence, refreshes the `--out` report, and offers to post only the new findings. It also reads the author's replies on each posted comment thread since the review and hands them to the Recheck agent as untrusted claims: a "fixed" claim the code does not bear out stays OPEN with counter-evidence, a rebuttal the code confirms closes the finding as WITHDRAWN, and threaded replies (acknowledgement, counter-evidence, or an answer to a question) are offered for posting into the existing thread. Posted comment bodies carry the finding ID so replies map back reliably. `--update` re-injects the full command instructions, so it stays reliable after a long session's context has been summarized; with a report path it also works in a fresh session.

Dry-run baseline on an 8-file PR: 16 agents, 7–13 minutes, 0.6–0.9M subagent tokens.

---

### Daily Architecture True-Up (Workflow)

```
/trueup-all                          (or /trueup-all financials parts)
  -> Discovers ~/code/fb/*/architecture/CLAUDE.md; reads the last report's "Open items"
  -> Invokes Workflow: ~/.claude/workflows/trueup-all.js  (args: fbRoot, date, contexts, carryForward)
       True-up phase (one agent per context, parallel): follows that CLAUDE.md's procedure —
         pull reference clones, check GitHub drift, document new contracts in ARCHITECTURE.md,
         refresh the CLAUDE.md factual baselines, resolve carried-forward items first
       Verify phase (one independent agent per context): re-runs the CLAUDE.md completeness
         checks + header date, repo count, clean clones, open PRs
       Repair phase (only on a failed verify): one repair agent, one re-verify;
         anything still open is carried forward, not failed
  -> Table per context (status, repos updated, new/archived/deleted, changes documented, verification)
  -> Writes fb/trueup-reports/<date>.md with "## Open items" (- <context>: <item>) that the next run reads
```

Baseline from the first runs (2026-10-05): one context with a week of catch-up took ~25 minutes and 4 agents; the full set runs seven contexts in parallel and is bounded by the largest (ident-int, 85 repos). A careful verifier usually finds one small thing, so "carried forward (1)" is a normal daily result; FAILED means a true-up was blocked or its agent died. Items that need a human decision are re-reported daily until the line is removed from the latest report.

---

### React Development with Review

```
/react-mf-scaffolder (scaffold project)
  -> react-mf-expert skill (architecture guidance)
  -> react-testing-expert skill (testing strategy)
  -> code-quality-reviewer agent (validate quality)
```

### Branch Workflow with Jira Context

```
/catchUpAndGetJira PROJ-123
  -> Builds branch diff context + fetches Jira details
  -> Work on the feature...
/codereview 42
  -> Reviews the PR
/mergeandresolve
  -> Merges master and resolves conflicts
```

## Configuration

### Environment Variables (for Jira & Confluence)

Required for `jira-story-creator` agent, `/get-jira`, `/catchUpAndGetJira`, and `/getConfluencePage` commands:

```bash
export JIRA_USER_EMAIL="your-email@company.com"
export JIRA_API_TOKEN="your-api-token"
export JIRA_BASE_URL="your-company.atlassian.net"
```

### External Rules

- **java-quarkus-scaffolder** references `~/.claude/java_rules.md` for comprehensive Java development guidelines. Ensure this file exists if using the Java agent.

## Best Practices

### When to Use Each Extension

| Scenario | Extension | Type |
|----------|-----------|------|
| "Is my implementation complete?" | gap-analysis | Agent |
| "Create Jira tasks from requirements" | jira-story-creator | Agent |
| "Document this schema" | schema-documentation | Agent |
| "Scaffold a React micro-frontend" | react-mf-scaffolder | Agent |
| "Scaffold a Quarkus service" | java-quarkus-scaffolder | Agent |
| "Review my code quality" | code-quality-reviewer | Agent |
| "Does this code do what was asked?" | functional-reviewer | Agent |
| "Check for performance issues" | performance-reviewer | Agent |
| "Review Lambda cold start performance (Java)" | lambda-performance-reviewer | Agent |
| "Review Lambda cold start performance (Node)" | node-lambda-performance-reviewer | Agent |
| "Check for security vulnerabilities" | security-reviewer | Agent |
| "Check ADR compliance" | adr-compliance-reviewer | Agent |
| "Full PR review (all dimensions)" | /review | Command |
| "Create a technical design doc" | tech-design | Agent |
| "Help me test this Jira story" | qa-testing-agent | Agent |
| "Build a complete project" | routing-agent | Agent |
| "Generate Terraform for this infra" | terraform-agent | Agent |
| "Triage and fix a batch of related bugs" | bug-bash-runner | Agent |
| "Run a bug-bash verification phase" | /bug-bash | Command |
| "Review this Java code" | java-quarkus-expert | Skill |
| "Help with React MF architecture" | react-mf-expert | Skill |
| "Help me write tests" | react-testing-expert | Skill |
| "What changed on this branch?" | /catchup | Command |
| "Get Jira issue details" | /get-jira | Command |
| "Create a pull request" | /create-pr | Command |

### Agent vs. Skill

- **Use an Agent** when you need something **generated** — a new project, a report, Jira stories, documentation
- **Use a Skill** when you need **expert advice** — code review, architecture guidance, troubleshooting

## Customization

### Modifying Extensions

All extensions are markdown files with clear section structure:

1. **YAML Frontmatter**: Metadata and configuration
2. **Overview**: Purpose and use cases
3. **Workflow**: Step-by-step process
4. **Patterns**: Technical implementation patterns
5. **Examples**: Usage examples and templates

Edit any `.md` file to customize behavior, add patterns, or adjust workflows.

### Adding New Extensions

**Agent** — Create a new `.md` file in `agents/`:

```markdown
---
name: your-agent-name
description: |
  PROACTIVELY use this agent when... MUST BE USED when...
tools: Read, Write, Edit, Bash, Glob, Grep, AskUserQuestion, TodoWrite
model: sonnet
---

# Your Agent Name

[Agent instructions here...]
```

**Skill** — Create a new `.md` file in `skills/`:

```markdown
---
name: your-skill-name
description: |
  Expert consultant for...
model: sonnet
---

# Your Skill Name

[Skill instructions here...]
```

**Command** — Create a new `.md` file in `commands/`:

```markdown
---
description: Short description of the command
argument-hint: [optional-args]
allowed-tools: Bash(git:*), Read, Glob
---

[Command instructions using $ARGUMENTS for user input...]
```

## Troubleshooting

### Agent Not Appearing in `/agents` Command

**Issue**: Agent file exists but doesn't show in agent list.

**Solution**: Ensure YAML frontmatter has all required fields (`name`, `description`, `tools`, `model`).

### Agent Not Auto-Invoking

**Issue**: Agent exists but Claude doesn't use it automatically.

**Solution**: Add proactive trigger language to `description`:
- "PROACTIVELY use this agent when..."
- "MUST BE USED when..."
- Include specific trigger scenarios

### Tool Access Errors

**Issue**: Agent tries to use a tool not in its `tools` list.

**Solution**: Add the required tool to the `tools` field in YAML frontmatter.

### Command Not Found

**Issue**: Slash command doesn't appear or doesn't work.

**Solution**: Ensure the `.md` file is in the `commands/` directory (project-level or user-level) and has a valid `description` in the frontmatter.

## Version History

- **v7.3 (2026-12)**: `/review1` verifies MEDIUM findings
  - The Verify phase now sends each MEDIUM finding to a skeptic too, under its own cap of 10 so MEDIUMs never take a slot from a CRITICAL/HIGH. A skeptic can confirm a MEDIUM, refute it (moves to Refuted) or downgrade it to LOW. LOW findings are still not verified. MEDIUMs are still pre-selected for posting; unverified ones are marked.
  - The ADR reviewer fetches the ADR repo and warns when the local `master` is behind `origin/master`; it never pulls. Reviewers can return `warnings` (caveats about the review, not findings), which the workflow passes through as `reviewerWarnings` and `/review1` prints above the findings and in the report.

- **v7.2 (2026-10)**: True-up open items and document hygiene
  - Open items carry stable ids (`<context>-<n>`); agents re-report carried items under the same id or list them as `resolved`. A person closes an item by adding its id to `fb/trueup-reports/closed.txt`. Each report adds `## Resolved this run` and a `## Human actions` digest grouped by Security, Operational, Decisions, Owner needed, Small fixes.
  - Document hygiene: ARCHITECTURE.md holds current state only. The `Last Updated` header is the date only (max 300 chars), table rows max 2,000 chars, no dated run-log entries. The verifier checks both limits. Rules are in the workflow and in every context CLAUDE.md.

- **v7.1 (2026-10)**: Daily bounded-context true-up as a Workflow
  - Added `/trueup-all` command and `workflows/trueup-all.js` — one true-up agent per `~/code/fb/<context>/architecture/` (follows that directory's CLAUDE.md), an independent verifier per context, one repair round, and carry-forward of open items between daily runs via `fb/trueup-reports/<date>.md`.
  - Companion layout change outside this repo: every bounded context now lives at `~/code/fb/<context>/{architecture,worktrees,pr-review}`, and the architecture doc was renamed `REPO_SUMMARY.md` → `ARCHITECTURE.md`. The zsh helpers in `.zshrc_fb` (`cdp*`, `cdr*`, `cdpn*`, `cfb`, `pps`…) point at the new paths.

- **v7.0 (2026-09)**: Workflow-orchestrated PR review, ported from [srhoton/dotfiles PR #53](https://github.com/srhoton/dotfiles/pull/53)
  - Added `/review1` command — six reviewers via the Workflow tool with schema-validated findings, `file:line` dedup, and an adversarial Verify phase (one skeptic per CRITICAL/HIGH finding returning CONFIRMED / REFUTED / DOWNGRADE). `--out <path>` writes the full review to markdown with YAML frontmatter; `--no-post` stops there for own-PR review files. Workflow-only; points at `/review` when the tool is unavailable. `/review` is unchanged as the comparison baseline.
  - Added `workflows/review1-fanout.js` — the orchestration script. Skeptics inherit the session model by default (`skepticModel` / `skepticEffort` args override) so models can be compared across runs. Follow-up mode via `priorFindings` adds a Recheck phase (RESOLVED/OPEN/WITHDRAWN per prior finding, plus a classification of the author's reply) so `/review1 --update` reconciles against the original numbering and the author's rebuttals instead of re-reading free-form. No per-agent verdict; review action defaults to Comment so developers can refute, with a nudge when a verified CRITICAL exists. CRITICAL/HIGH/MEDIUM pre-selected for posting.
  - Added `data-side-effects-reviewer` agent — blast radius on already-persisted data (re-keying, unguarded status overwrites, schema bumps without companion artifacts, backfill safety). Adopted verbatim.
  - Added `knowledge/defect-classes.md` — eight fix-round defect-class heuristics checked by the functional and data-side-effects reviewers. History lines are placeholders for Fullbay incidents.
  - Added `knowledge/conventions.md` — team conventions with fixed severities, read by all six reviewers. Starts with QAC/Xray test tags (placeholders LOW, re-mapped or stripped IDs MEDIUM) after five early runs rated placeholder tags MEDIUM as pattern inconsistency.
  - New `workflows/` and `knowledge/` directories are symlinked into `~/.claude` as whole directories; documented under Installation.
  - README correction: `/review` runs four reviewers, not five — ADR compliance was never in its dispatch list.

- **v6.2 (2026-08)**: Lambda performance reviewers upgraded from M10 load-test remediation (PARTS-1455)
  - Added `node-lambda-performance-reviewer` agent — Node/TypeScript Lambda sibling of the Java reviewer. Bundle-composition audit (barrel vs subpath imports of exports-map libs, esbuild metafile, `moduleResolution: bundler`), auth-token lifecycle under concurrency (singleton + init prefetch + expiry buffer + SigV4 nonce replay), observability tax (ADOT layer parse vs activation, in-process lite-SDK tracing checklist, credential-leak checks), and self-enforcing guardrails (lint bans, packaging/bundle contract tests, calibrated cold-start budgets). Includes a measured cold-start calibration table.
  - Upgraded `lambda-performance-reviewer` (Java) — SnapStart checkpoint-priming checklist (prime the real hot endpoint, permanent seed data, `@Priority(1)` startup ordering, fail-closed redaction, priming outcome probes), post-restore connection lifecycle (CRaC weak-ref pitfall, no-op close() leaks, TTL-manufactured stalls, 400ms connect + safe single retry), honest error semantics under DynamoDB throttling (cancellation-reason guard → retryable 503), sparse-GSI and tombstone-amplification patterns, and Logs Insights queries splitting first-invoke-after-restore percentiles with day-binned before/after comparison.

- **v6.1 (2026-05)**: Bug-bash hardening from real-world use
  - **Worktree warmup added to Phase 2.1** — env file copy (`.env`, `.env.local.test`), `refresh_codeartifact_token`, `pnpm i`, `pnpm build`. Prevents the `--no-verify` trap where the pre-commit hook's `test:int` couldn't reach GraphQL.
  - **Slack MCP tool added to `bug-bash-runner` tool list** — `mcp__plugin_slack_slack__slack_send_message`. Closes the gap where v6.0's Phase 2.7 told the agent to post but didn't grant the tool.
  - **Phase 2.5 (runtime green-check) hardened** — now explicitly mandatory before 2.6; requires `/tmp/<TICKET>-after-fix-<timestamp>.png` paired with the Phase 1 before-screenshot. Green tests without a runtime pass is not a complete fix.
  - **Port :8090 contention guidance added to Phase 2.8** — three ranked mitigations for parallel commit-hook collisions (serialize / stagger / port override). Explicit "do NOT default to `--no-verify`" callout.
  - **New Section 1.7 (Refinement and correction addenda)** — codifies the addendum-comment pattern for when later findings refine or contradict an earlier Jira verdict. Originals are never edited; later evidence lands as a new comment with the canonical "Follow-up from live verification" or "Correction to the YYYY-MM-DD follow-up" shape.
  - **Phase 2.7 expanded with a Jira verification comment** — after the PR opens and Slack lands, post a short canonical comment on the Jira ticket itself with date, what was verified live, after-screenshot path, and PR link. Closes the audit trail on the ticket side, not just the PR side.

- **v6.0 (2026-05)**: Bug-bash workflow
  - Added `bug-bash-runner` agent — two-phase batched bug triage + per-ticket TDD fix loop with mandatory verify→pause→fix checkpoint
  - Added `/bug-bash` slash command — kicks off the bug-bash-runner in triage-only mode against a list of Jira keys or an umbrella in a multi-repo CWD
  - Memory-driven design: project knobs (Jira field/transition IDs, Slack channel, dev-server port) come from auto-memory so the agent is portable across projects without prompt edits

- **v5.0 (2026-04)**: Review pipeline and specialized reviewers
  - Added `/review` command — orchestrates 5 parallel reviewers on a PR and submits an atomic GitHub review with inline comments
  - Added `functional-reviewer` agent — verifies code does what was requested, returns APPROVED/NEEDS_CHANGES
  - Added `performance-reviewer` agent — algorithmic complexity, I/O, scalability analysis with PASS/FAIL verdict
  - Added `lambda-performance-reviewer` agent — specialized Java/Quarkus Lambda reviewer with live CloudWatch/X-Ray observability
  - Added `security-reviewer` agent — OWASP Top 10, input validation, crypto audit with PASS/FAIL verdict
  - Rewrote `adr-compliance-reviewer` to dynamically load ADRs from the `architecture-decisions` repository instead of hardcoded checks
  - Changed `code-quality-reviewer` model from sonnet to opus
  - Fixed broken markdown code fence in `PIPELINE-GUIDE.md`

- **v4.0 (2026-02)**: Pipeline, new agents, and expanded commands
  - Added `PIPELINE-GUIDE.md` — comprehensive 5-step feature analysis pipeline how-to
  - Added `qa-testing-agent` for QA lifecycle guidance, test plans, and Jira result posting
  - Added `routing-agent` for SDLC orchestration across language-specific subagents
  - Added `terraform-agent` for Terraform IaC generation with AWS best practices
  - Major rewrite of `jira-story-creator` agent
  - Added 11 new slash commands: `/extract-critical-path`, `/extract-feature-designs`, `/feature-gap-analysis`, `/industry-standards-review`, `/create-jira-stories`, `/post-jira-comment`, `/qa-test-plan`, `/createReview`, `/figma-extract`, `/getLatestClaudeReleaseNotes`, `/codeReviewUpdate`

- **v3.0 (2025-02)**: Added skills, commands, and new agents
  - Added `skills/` directory with expert consultants (java-quarkus-expert, react-mf-expert, react-testing-expert)
  - Added `commands/` directory with 11 workflow slash commands
  - Added `adr-compliance-reviewer` agent
  - Added `tech-design` agent
  - Renamed `react-mf-agent` to `react-mf-scaffolder` (consulting moved to react-mf-expert skill)
  - Renamed `java-quarkus-agent` to `java-quarkus-scaffolder` (consulting moved to java-quarkus-expert skill)

- **v2.0 (2025-01-17)**: Split gap-analysis into two focused agents
  - gap-analysis: Phases 0-0.5 (analysis and review)
  - jira-story-creator: Phases 1-5 (Jira story creation)
  - Added cross-references between agents
  - Improved separation of concerns

- **v1.0 (2025-01-14)**: Initial agent collection
  - gap-analysis (combined workflow)
  - schema-documentation
  - react-mf-agent
  - java-quarkus-agent
  - code-quality-reviewer

## Contributing

When adding or modifying extensions:

1. Follow YAML frontmatter structure
2. Include proactive trigger language (agents)
3. Specify explicit tool list (agents)
4. Keep extensions focused (single responsibility)
5. Add cross-references to related agents/skills
6. Document clear activation scenarios
7. Test automatic invocation

## License

[Your License Here]

## Support

For issues or questions about these extensions, please [create an issue](#) or contact the maintainers.
