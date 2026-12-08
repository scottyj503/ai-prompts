export const meta = {
  name: 'trueup-all',
  description: 'Run every bounded context true-up (pull reference clones, check GitHub drift, document new contracts in ARCHITECTURE.md) in parallel, then independently verify each one',
  phases: [
    { title: 'True-up', detail: 'one agent per context runs the true-up procedure from its architecture/CLAUDE.md' },
    { title: 'Verify', detail: 'one independent checker per context re-runs the completeness checks' },
    { title: 'Repair', detail: 'only for contexts whose verification failed: one repair agent, one re-verify; anything still open is carried forward to the next run' },
  ],
}

// Invoked by ~/.claude/commands/trueup-all.md. Each bounded context under ~/code/fb/<context>/architecture/
// holds reference clones plus ARCHITECTURE.md and a CLAUDE.md whose "True-Up Procedure" section defines the work.
//
// args: {
//   fbRoot: string,                 absolute path of the fb directory (e.g. /Users/scottjones/code/fb)
//   date: string,                   today's date as YYYY-MM-DD (scripts cannot call Date; the command passes it)
//   contexts: [{ name, dir }],      name = context folder (e.g. 'financials'); dir = absolute architecture/ path
//   verify?: boolean,               default true; false skips the Verify and Repair phases
//   model?: string,                 model for every subagent; default 'sonnet' (pinned, not inherited from the session)
//   models?: { trueup?, verify?, repair? }  per-phase override of `model`, e.g. { trueup: 'opus' }
//   carryForward?: { [name]: string[] }  open items per context from the previous run's report, each prefixed with its
//                                   stable id in brackets, e.g. "[data-platform-17] text" (unresolved
//                                   verification problems and needs-a-human notes); the true-up agent checks them first
// }
const { fbRoot, date, contexts } = args
const doVerify = args.verify !== false
const MODEL = args.model || 'sonnet'
const M = Object.assign({ trueup: MODEL, verify: MODEL, repair: MODEL }, args.models || {})
const carryForward = (args.carryForward && typeof args.carryForward === 'object') ? args.carryForward : {}
if (!fbRoot || !date || !Array.isArray(contexts) || contexts.length === 0) {
  throw new Error('trueup-all: args.fbRoot (string), args.date (YYYY-MM-DD) and args.contexts ([{name, dir}]) are required')
}
for (const c of contexts) {
  if (!c || !c.name || !c.dir) throw new Error('trueup-all: every context needs { name, dir }')
}

const TRUEUP_SCHEMA = {
  type: 'object',
  required: ['status', 'reposTotal', 'reposUpdated', 'newRepos', 'archivedRepos', 'deletedRepos', 'changesDocumented', 'issues'],
  properties: {
    status: { type: 'string', enum: ['completed', 'partial', 'blocked'], description: 'completed = every step of the procedure ran; partial = some steps skipped (say which in issues); blocked = could not start' },
    reposTotal: { type: 'integer', description: 'number of repo clones in the directory after the true-up' },
    reposUpdated: { type: 'array', items: { type: 'string' }, description: 'clones whose git pull brought new commits' },
    newRepos: { type: 'array', items: { type: 'string' }, description: 'repos found on GitHub and cloned during this run' },
    archivedRepos: { type: 'array', items: { type: 'string' }, description: 'repos newly marked Archived in ARCHITECTURE.md' },
    deletedRepos: { type: 'array', items: { type: 'string' }, description: 'repos newly marked Deleted in ARCHITECTURE.md' },
    changesDocumented: { type: 'array', items: { type: 'string' }, description: 'one line per contract change written into ARCHITECTURE.md (new query/mutation, event, endpoint, expose, pattern)' },
    headerUpdated: { type: 'boolean', description: 'Last Updated (and Total Repos if changed) set in the ARCHITECTURE.md header' },
    issues: {
      type: 'array',
      description: 'ONLY items that still need action after this run: a decision only a human can make, something you could not resolve or verify, a failed pull or gh error, a skipped step. Each is carried forward to the next run, so do not put status notes, confirmations, counts or things you already fixed here',
      items: {
        type: 'object',
        required: ['id', 'text'],
        properties: {
          id: { type: 'string', description: 'the item id exactly as given in OPEN ITEMS FROM THE PREVIOUS RUN (e.g. "data-platform-17") when re-reporting a carried item; an empty string for an item first found in this run. Never invent or renumber ids' },
          kind: { type: 'string', enum: ['security', 'operational', 'decision', 'owner', 'fix'], description: 'security = exposed secret or authz gap; operational = a deploy/apply/run step someone must perform or confirm; decision = product or engineering choice; owner = needs an owner or ticket; fix = small code/doc correction in a repo' },
          text: { type: 'string', description: 'current state of the item in one or two sentences. State what is true now; do not append a dated history of previous runs' },
        },
      },
    },
    resolved: {
      type: 'array',
      description: 'carried items (by id) that this run found resolved in the code or document, with the evidence',
      items: { type: 'object', required: ['id', 'how'], properties: { id: { type: 'string' }, how: { type: 'string' } } },
    },
    notes: { type: 'array', items: { type: 'string' }, description: 'informational observations for the report that need no action and are NOT carried forward: things you confirmed unchanged, post-write drift you noticed, tips for the next run, counts and reconciliations' },
  },
}

const VERIFY_SCHEMA = {
  type: 'object',
  required: ['passed', 'problems'],
  properties: {
    passed: { type: 'boolean' },
    headerDate: { type: 'string', description: 'the Last Updated value found in the ARCHITECTURE.md header' },
    problems: { type: 'array', items: { type: 'string' }, description: 'each failed check, specific enough that a repair agent can act on it (e.g. "mutation createFoo in schema.graphql not in ARCHITECTURE.md")' },
  },
}

const REPAIR_SCHEMA = {
  type: 'object',
  required: ['fixed', 'unfixed'],
  properties: {
    fixed: { type: 'array', items: { type: 'string' } },
    unfixed: { type: 'array', items: { type: 'string' }, description: 'ONLY listed problems you could not fix, with why. Empty when everything was fixed; observations and advice for a human do not belong here (they would be carried forward as open items)' },
  },
}

const SCOPE = (dir, name) =>
  `SCOPE BOUNDS: (1) ${dir} is your ENTIRE scope; do not touch other directories under ${fbRoot}; ` +
  '(2) do not spawn further agents; (3) do not ask the user questions; make routine decisions yourself and ' +
  'record anything that genuinely needs a human in the issues list, then keep going with the remaining steps; ' +
  '(4) the only files you edit are ARCHITECTURE.md and CLAUDE.md; in CLAUDE.md change only the factual baselines the ' +
  'procedure uses as reference points (counts such as "3Q/1M at last write", "as of <date>" notes, tracked-gap lists), ' +
  'never its steps, structure or trigger phrases; ' +
  'the only git operations on the clones are checkout of the default branch and pull, plus cloning new repos into this directory; ' +
  `(5) the scratchpad directory is SHARED by every agent running in parallel, so never write a helper script or temp file at its top level: ` +
  `put everything you create there under a subdirectory named ${name}-<phase> (e.g. scratchpad/<context>-<phase>/), use that path when you run it, ` +
  'and re-read a script immediately before executing it if there is any chance another agent wrote to the same path.'

const MAX_HEADER = 300
const MAX_ROW = 2000
const HYGIENE =
  'DOCUMENT HYGIENE (ARCHITECTURE.md describes the architecture as it is now; per-run history belongs in the true-up report, never in the doc): ' +
  `(a) the header **Last Updated:** line is the date only, at most ${MAX_HEADER} characters — no pull counts, PR movements or run commentary; ` +
  `(b) no table row may exceed ${MAX_ROW} characters — table cells state current state and are REWRITTEN, never appended to with dated sentences; ` +
  '(c) do not add dated per-run entries ("10-14: …", "re-verified 2026-10-09", "unchanged since …") to any section; when something changes, update the ' +
  'text in place. Dated facts that are part of the architecture (a repo created on a date, a merge that introduced a contract) are fine; ' +
  '(d) before finishing, find any header line or table row over the limits above, or any run-log paragraph, and condense it to current state. ' +
  'Keep the facts that describe the system; drop the history of when each fact was checked.'

const carryForwardNote = (c) => {
  const items = Array.isArray(carryForward[c.name]) ? carryForward[c.name].filter(Boolean) : []
  if (!items.length) return ''
  return 'OPEN ITEMS FROM THE PREVIOUS RUN (check these first). Each starts with its id in brackets. For each one: if the code ' +
    'or document now shows it resolved, list it in resolved with the evidence; otherwise re-report it in issues with the SAME id and ' +
    'its current state rewritten in one or two sentences (do not append "still unchanged as of <date>" history):\n' +
    items.map((it, i) => `${i + 1}. ${it}`).join('\n') + '\n\n'
}

const trueupPrompt = (c) =>
  `You are running the "true-up" procedure for the ${c.name} bounded context.\n\n` +
  `Working directory: ${c.dir} (use absolute paths or cd there in every Bash call; the session cwd is elsewhere).\n` +
  `Today's date is ${date}; use it wherever the procedure asks for the current date.\n\n` +
  `First read ${c.dir}/CLAUDE.md in full. It defines the procedure: its "True-Up Procedure" section lists numbered ` +
  'steps (pull all repos, check GitHub for drift, update dates, document new content, verify completeness, update ' +
  'the header). Follow every step in order, exactly as written there, against the ARCHITECTURE.md in the same directory. ' +
  'Step "Document new content" is the one that matters most: inspect what actually changed in the pulled repos and ' +
  'write the new contracts into the document, do not just bump dates.\n\n' +
  carryForwardNote(c) +
  HYGIENE + '\n\n' +
  SCOPE(c.dir, c.name) + '\n\n' +
  'Your final output is data, not a message: return the structured summary. List every clone that received new ' +
  'commits, every repo you cloned, archived or marked deleted, and one line per contract change you documented. ' +
  'Keep issues strictly to what still needs a human or remains unresolved (they are carried forward daily); put ' +
  'everything informational in notes.'

const verifyPrompt = (c, t) =>
  `Independently verify the true-up just performed for the ${c.name} bounded context in ${c.dir}. ` +
  'You did not perform it; be skeptical and check the artefacts, not the claims.\n\n' +
  `Read ${c.dir}/CLAUDE.md and run the checks in its "Verify completeness" step (and any other verification ` +
  'commands it defines) against ARCHITECTURE.md. Then also check: (a) the ARCHITECTURE.md header Last Updated is ' +
  `${date}; (b) the header Total Repos count matches the number of repo clones present (respecting how that ` +
  'CLAUDE.md counts archived ones); (c) every clone is on its default branch with a clean tree and is not behind ' +
  'its remote (git status -sb); (d) the document contains no references to the old file name REPO_SUMMARY.md; ' +
  `(e) the **Last Updated:** header line is at most ${MAX_HEADER} characters; (f) no markdown table row is longer than ${MAX_ROW} characters ` +
  '(report each offender by line number and length).\n\n' +
  `The true-up agent reported: ${JSON.stringify(t)}\n\n` +
  SCOPE(c.dir, c.name) + ' Do not edit anything in this verification pass.\n\n' +
  'Return passed=true only if every check passes. Each problem must be specific enough to act on.'

const repairPrompt = (c, v) =>
  `The true-up for the ${c.name} bounded context in ${c.dir} failed verification. Fix these problems:\n` +
  v.problems.map((p, i) => `${i + 1}. ${p}`).join('\n') + '\n\n' +
  `Read ${c.dir}/CLAUDE.md first and follow its conventions for ARCHITECTURE.md (domain groupings, table formats, ` +
  `header fields, the Architecture Standard section). Today's date is ${date}.\n\n` +
  HYGIENE + '\n\n' +
  SCOPE(c.dir, c.name) + '\n\n' +
  'Return what you fixed and what you could not.'

log(`true-up: ${contexts.length} context(s): ${contexts.map((c) => c.name).join(', ')}${doVerify ? '' : ' (verification skipped)'}; models: true-up=${M.trueup} verify=${M.verify} repair=${M.repair}`)

const results = await pipeline(
  contexts,
  (c) => agent(trueupPrompt(c), { label: `trueup:${c.name}`, phase: 'True-up', schema: TRUEUP_SCHEMA, model: M.trueup }),
  async (t, c) => {
    if (!t) return { context: c.name, dir: c.dir, trueup: null, verify: null, repair: null, verifyStatus: 'failed' }
    if (!doVerify || t.status === 'blocked') return { context: c.name, dir: c.dir, trueup: t, verify: null, repair: null, verifyStatus: t.status === 'blocked' ? 'failed' : 'skipped' }
    let v = await agent(verifyPrompt(c, t), { label: `verify:${c.name}`, phase: 'Verify', schema: VERIFY_SCHEMA, model: M.verify })
    let repair = null
    if (v && !v.passed && v.problems.length) {
      log(`${c.name}: verification found ${v.problems.length} problem(s), repairing`)
      repair = await agent(repairPrompt(c, v), { label: `repair:${c.name}`, phase: 'Repair', schema: REPAIR_SCHEMA, model: M.repair })
      if (repair) {
        const v2 = await agent(verifyPrompt(c, t), { label: `reverify:${c.name}`, phase: 'Repair', schema: VERIFY_SCHEMA, model: M.verify })
        if (v2) v = v2
      }
    }
    const verifyStatus = !v ? 'unverified' : v.passed ? 'passed' : 'carried_forward'
    return { context: c.name, dir: c.dir, trueup: t, verify: v, repair, verifyStatus }
  },
)

const rows = results.filter(Boolean)
const summary = {
  contexts: contexts.length,
  completed: rows.filter((r) => r.trueup && r.trueup.status === 'completed').length,
  partial: rows.filter((r) => r.trueup && r.trueup.status === 'partial').length,
  blocked: rows.filter((r) => r.trueup && r.trueup.status === 'blocked').length,
  agentFailed: contexts.length - rows.filter((r) => r.trueup).length,
  verified: rows.filter((r) => r.verify && r.verify.passed).length,
  carriedForward: rows.filter((r) => r.verifyStatus === 'carried_forward').length,
  failed: rows.filter((r) => r.verifyStatus === 'failed').length,
  repaired: rows.filter((r) => r.repair).length,
  reposUpdated: rows.reduce((n, r) => n + (r.trueup ? r.trueup.reposUpdated.length : 0), 0),
  changesDocumented: rows.reduce((n, r) => n + (r.trueup ? r.trueup.changesDocumented.length : 0), 0),
}
log(`true-up done: ${summary.completed}/${summary.contexts} completed, ${summary.verified} verified, ${summary.carriedForward} carried forward, ${summary.reposUpdated} repos updated, ${summary.changesDocumented} changes documented`)

return { date, fbRoot, models: M, summary, results: rows }
